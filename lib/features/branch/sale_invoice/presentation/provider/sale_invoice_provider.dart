import 'dart:async';
import 'dart:math';

import '../../../branch_counters/presentation/branch_counter_providers.dart'
    show myCounterIdProvider, branchCountersProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../../superadmin/branch/presentation/providers/branch_provider.dart';
import '../../../../superadmin/discount/data/model/b1g1_offer_model.dart';
import '../../../../superadmin/discount/data/model/sale_discount_tier_model.dart';
import '../../../../superadmin/discount/presentation/providers/b1g1_offer_provider.dart';
import '../../../../superadmin/discount/presentation/providers/sale_discount_tier_provider.dart';
import '../../../shared/current_branch_provider.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../branch_stock_inventory/presentation/povider/branch_stock_store.dart';
import '../../../customer/data/model/customer_model.dart';
import '../../../customer/presentation/providers/customer_provider.dart';
import 'employee_changes_provider.dart';
import '../../data/datasource/sale_invoice_datasource.dart';
import '../../data/model/sale_invoice_model.dart';
import '../../data/repository/sale_invoice_repository.dart';
import 'package:safishoe_app/core/utils/money.dart';
import 'package:safishoe_app/core/utils/error_text.dart';

// Selectors import `show branchStockCacheProvider` from this file.
export '../../../branch_stock_inventory/presentation/povider/branch_stock_store.dart'
    show branchStockCacheProvider;

// ── Infrastructure ────────────────────────────────────────────────────────

final saleInvoiceDatasourceProvider = Provider<SaleInvoiceDatasource>(
  (ref) => SaleInvoiceDatasource(Supabase.instance.client),
);

final saleInvoiceRepositoryProvider = Provider<SaleInvoiceRepository>(
  (ref) => SaleInvoiceRepository(ref.read(saleInvoiceDatasourceProvider)),
);

// ── Lookups ───────────────────────────────────────────────────────────────

/// Salesmen of the current branch. Loaded once per branch and reloaded only
/// when an employee really changes (see [employeeChangesProvider]) or on a
/// manual refresh — NOT on every sale (which only updates salary totals).
/// `retry` is off so a failure never loops.
final salesmenProvider = FutureProvider<List<EmployeeLookupItem>>((ref) async {
  final branchId = ref.watch(currentBranchIdProvider);
  if (branchId.isEmpty) return const [];
  ref.watch(employeeChangesProvider(branchId));
  final list = await ref
      .read(saleInvoiceRepositoryProvider)
      .getSalesmen(branchId);
  ref.read(employeeSignaturesProvider(branchId)).seed(list, branchId);
  return list;
}, retry: (_, _) => null);

/// Current branch ka (ek hi) manager — role='manager', employee_salary se.
/// Null = branch ko koi manager assign nahi → sale block ho jati hai.
final branchManagerProvider = FutureProvider<EmployeeLookupItem?>((ref) async {
  final branchId = ref.watch(currentBranchIdProvider);
  if (branchId.isEmpty) return null;
  // Reloads only on a real employee change (manager added / removed).
  ref.watch(employeeChangesProvider(branchId));
  // Manager khud login ho to sale usi ke counter/commission par jati hai.
  final user = ref.watch(authProvider).user;
  final manager = await ref
      .read(saleInvoiceRepositoryProvider)
      .getBranchManager(
        branchId,
        preferUserId: (user?.isManager ?? false) ? user!.id : null,
      );
  if (manager != null) {
    ref.read(employeeSignaturesProvider(branchId)).seed([manager], branchId);
  }
  return manager;
}, retry: (_, _) => null);

/// Users screen se is branch ko assign hua manager (naam) — salary set na ho
/// tab bhi. Banner mein "salary missing" aur "manager nahi" ka farq batata hai.
final assignedManagerNameProvider = FutureProvider<String?>((ref) {
  ref.watch(tableChangesProvider('user_branches'));
  return ref
      .read(saleInvoiceRepositoryProvider)
      .getAssignedManagerName(ref.watch(currentBranchIdProvider));
});

final customersForSaleProvider = FutureProvider<List<CustomerModel>>(
  (ref) => ref
      .read(customerRepositoryProvider)
      .getCustomersByBranch(ref.watch(currentBranchIdProvider)),
);

final bankEntriesForSaleProvider = FutureProvider<List<BankEntryLookupItem>>(
  (ref) => ref
      .read(saleInvoiceRepositoryProvider)
      .getBankEntries(ref.watch(currentBranchIdProvider)),
);

final printersForSaleProvider = FutureProvider<List<PrinterLookupItem>>((
  ref,
) async {
  final branchId = ref.watch(currentBranchIdProvider);
  // Pehle counters load hon — warna myCounterIdProvider null aata hai aur
  // filter nahi lagta, to branch ki pehli printer (galat logo) chun li jati.
  if (branchId.isNotEmpty) {
    await ref.watch(branchCountersProvider(branchId).future);
  }
  return ref
      .read(saleInvoiceRepositoryProvider)
      .getPrinters(branchId, counterId: ref.watch(myCounterIdProvider));
});

/// Superadmin ki "Discount → Branch Invoice Discount" screen se set hota hai —
/// is branch ki HAR sale invoice par itna % extra discount khud lagta hai
/// (cashier edit nahi kar sakta). 0 = koi extra discount nahi.
final currentBranchMaxInvoiceDiscountPctProvider = FutureProvider<double>((
  ref,
) async {
  final branchId = ref.watch(currentBranchIdProvider);
  // Realtime — superadmin limit badle to har branch ki screen par turant
  // naya value (page refresh ki zaroorat nahi).
  ref.watch(tableChangesProvider('branches'));
  if (branchId.isEmpty) return 0;
  final branch = await ref
      .read(branchRepositoryProvider)
      .getBranchById(branchId);
  return branch.maxInvoiceDiscountPct;
});

// ── Invoice list ──────────────────────────────────────────────────────────

class SaleInvoiceListState {
  final List<SaleInvoiceModel> invoices;
  final bool isLoading;
  final String? error;

  const SaleInvoiceListState({
    this.invoices = const [],
    this.isLoading = false,
    this.error,
  });

  /// Returns/exchanges ke baad net total.
  double get totalAmount => invoices.fold(0, (s, i) => s + i.netAmount);

  SaleInvoiceListState copyWith({
    List<SaleInvoiceModel>? invoices,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) => SaleInvoiceListState(
    invoices: invoices ?? this.invoices,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : error ?? this.error,
  );
}

class SaleInvoiceListNotifier extends StateNotifier<SaleInvoiceListState> {
  final SaleInvoiceRepository _repo;
  final String _branchId;
  final String? _counterId;

  SaleInvoiceListNotifier(this._repo, this._branchId, [this._counterId])
    : super(const SaleInvoiceListState());

  Future<void> loadInvoices() async {
    if (_branchId.isEmpty) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      // Counter par assign manager ko sirf apne counter ki invoices.
      final list = await _repo.getInvoices(_branchId, counterId: _counterId);
      state = state.copyWith(invoices: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: friendlyError(e));
    }
  }
}

final saleInvoiceListProvider =
    StateNotifierProvider<SaleInvoiceListNotifier, SaleInvoiceListState>(
      (ref) => SaleInvoiceListNotifier(
        ref.read(saleInvoiceRepositoryProvider),
        ref.watch(currentBranchIdProvider),
        ref.watch(myCounterIdProvider),
      ),
    );

/// Sale Exchange ki list: sab branches ki, ek din ki invoices. Alag provider
/// hai taake baqi jagah (jaise claim dialog) ki apni-branch list na badle.
class SaleInvoiceDayListNotifier extends StateNotifier<SaleInvoiceListState> {
  final SaleInvoiceRepository _repo;

  /// Tez search / date badalne par purana jawab naye ko overwrite na kare.
  int _seq = 0;

  SaleInvoiceDayListNotifier(this._repo) : super(const SaleInvoiceListState());

  Future<void> loadByDate(DateTime date, {String search = ''}) async {
    final seq = ++_seq;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final from = DateTime(date.year, date.month, date.day);
      final to = DateTime(date.year, date.month, date.day + 1);
      final list = await _repo.getAllBranchInvoicesByDate(
        from,
        to,
        search: search,
      );
      if (!mounted || seq != _seq) return;
      state = state.copyWith(invoices: list, isLoading: false);
    } catch (e) {
      if (!mounted || seq != _seq) return;
      state = state.copyWith(isLoading: false, error: friendlyError(e));
    }
  }
}

final exchangeInvoiceListProvider =
    StateNotifierProvider<SaleInvoiceDayListNotifier, SaleInvoiceListState>(
      (ref) =>
          SaleInvoiceDayListNotifier(ref.read(saleInvoiceRepositoryProvider)),
    );

// ── Cart / active invoice state ───────────────────────────────────────────

/// 1 loyalty point = itne rupay. DB (loyalty_redeem_migration.sql) bhi
/// 1 point = Rs 1 maanta hai — rate badlein to wahan ka check bhi badlein.
const double rupeesPerPoint = 1;

class SaleInvoiceState {
  final String invoiceNumber;
  final bool invoiceLoading;
  final String paymentType; // cash | card | cash_card
  final double cashAmount; // only used when paymentType == 'cash_card'
  final CustomerModel? customer;
  final EmployeeLookupItem? salesman;
  final EmployeeLookupItem? manager;
  final BankEntryLookupItem? bankEntry;
  final PrinterLookupItem? printer;
  final String note;
  final List<SaleCartItem> cartItems;

  /// Invoice-wise extra discount as a percentage of [itemsTotal]. Branch ke
  /// max % (superadmin set) tak clamp hota hai. Rupees amount [invoiceDiscount]
  /// getter se nikalta hai taaki cart badalne par apne aap recalculate ho.
  final double invoiceDiscountPct;

  /// Cashier ne "Use Points" mein jitne points likhe. Asal mein lagne wale
  /// [pointsRedeemed] hain (balance aur bill tak mehdood).
  final int pointsToUse;

  /// Admin ka tay kiya hua fixed % (Branch Invoice Discount screen) — har
  /// invoice par khud lagta hai; B1G1 ya tier discount ho to nahi lagta.
  final double branchDiscountPct;

  /// Head office ki "Sale Discount Tiers" screen se — sab tiers, highest
  /// min_sale_amount pehle. Load hote hi ek dafa fetch ho jate hain.
  final List<SaleDiscountTierModel> discountTiers;

  /// Aaj chalne wale Buy 1 Get 1 offers (admin ki "Discount → Buy 1 Get 1").
  final List<B1g1OfferModel> b1g1Offers;
  final bool isSaving;
  final String? error;
  final SaleInvoiceModel? lastSavedInvoice;

  const SaleInvoiceState({
    this.invoiceNumber = '',
    this.invoiceLoading = false,
    this.paymentType = 'cash',
    this.cashAmount = 0,
    this.customer,
    this.salesman,
    this.manager,
    this.bankEntry,
    this.printer,
    this.note = '',
    this.cartItems = const [],
    this.invoiceDiscountPct = 0,
    this.pointsToUse = 0,
    this.branchDiscountPct = 0,
    this.discountTiers = const [],
    this.b1g1Offers = const [],
    this.isSaving = false,
    this.error,
    this.lastSavedInvoice,
  });

  /// Cart mein koi item B1G1 mein free gaya — phir koi aur discount nahi.
  bool get b1g1Applied => cartItems.any((i) => i.b1g1FreeQty > 0);

  /// B1G1 mein free gaye units ki qeemat.
  double get b1g1Discount =>
      cartItems.fold(0, (sum, i) => sum + i.b1g1Discount);

  /// Invoice-wise extra discount, rupees mein — % of items total.
  double get invoiceDiscount => manualDiscountLocked
      ? 0
      : roundMoney(itemsTotal * invoiceDiscountPct / 100);

  /// B1G1 ya head office ka auto (tier) discount lagne par cashier ka manual
  /// "Extra Discount %" disable — dono discount stack nahi hote.
  bool get manualDiscountLocked => b1g1Applied || matchedDiscountTier != null;

  /// Head office ki tier jo [itemsTotal] par qualify karti hai — sab se
  /// zyada min_sale_amount wali jeet ti hai (stacking nahi hoti).
  SaleDiscountTierModel? get matchedDiscountTier {
    final eligible = discountTiers.where((t) => itemsTotal >= t.minSaleAmount);
    if (eligible.isEmpty) return null;
    return eligible.reduce(
      (a, b) => a.minSaleAmount >= b.minSaleAmount ? a : b,
    );
  }

  /// Matched tier ka discount, rupees mein — cashier isko badal nahi sakta,
  /// items total qualify hote hi automatically lagta hai.
  double get autoDiscount =>
      b1g1Applied ? 0 : matchedDiscountTier?.discountFor(itemsTotal) ?? 0;

  /// 'cash_card' ke liye card portion = total - cash (0 se kam nahi ho sakta).
  double get cardAmount => (totalAmount - cashAmount).clamp(0, double.infinity);

  double get subtotal =>
      cartItems.fold(0, (sum, i) => sum + (i.salePrice * i.quantity));

  /// Item-wise discount (B1G1 ke ilawa).
  double get itemDiscount =>
      cartItems.fold(0, (sum, i) => sum + (i.discountAmount * i.quantity));

  /// Item-wise + B1G1 free — invoice ke total_discount mein yahi jata hai.
  double get totalDiscount => itemDiscount + b1g1Discount;

  /// Items ka net total, invoice-wise extra discount lagne se pehle.
  double get itemsTotal => cartItems.fold(0, (sum, i) => sum + i.lineTotal);

  /// Baqi sab discounts ke baad ka bill — points is par lagte hain.
  double get amountBeforePoints =>
      (itemsTotal - invoiceDiscount - autoDiscount).clamp(0, double.infinity);

  /// Is bill par zyada se zyada kitne points lag sakte hain.
  int get maxRedeemablePoints {
    final c = customer;
    if (c == null || c.isWalkIn) return 0;
    return min(max(c.loyaltyPoints, 0), amountBeforePoints.floor());
  }

  /// Cart kam ho to khud ghat jate hain.
  int get pointsRedeemed => min(pointsToUse, maxRedeemablePoints);

  double get pointsDiscount => pointsRedeemed * rupeesPerPoint;

  double get totalAmount => amountBeforePoints - pointsDiscount;
  int get totalQuantity => cartItems.fold(0, (sum, i) => sum + i.quantity);

  SaleInvoiceState copyWith({
    String? invoiceNumber,
    bool? invoiceLoading,
    String? paymentType,
    double? cashAmount,
    CustomerModel? customer,
    bool clearCustomer = false,
    EmployeeLookupItem? salesman,
    bool clearSalesman = false,
    EmployeeLookupItem? manager,
    bool clearManager = false,
    BankEntryLookupItem? bankEntry,
    bool clearBankEntry = false,
    PrinterLookupItem? printer,
    bool clearPrinter = false,
    String? note,
    List<SaleCartItem>? cartItems,
    double? invoiceDiscountPct,
    int? pointsToUse,
    double? branchDiscountPct,
    List<SaleDiscountTierModel>? discountTiers,
    List<B1g1OfferModel>? b1g1Offers,
    bool? isSaving,
    String? error,
    bool clearError = false,
    SaleInvoiceModel? lastSavedInvoice,
  }) => SaleInvoiceState(
    invoiceNumber: invoiceNumber ?? this.invoiceNumber,
    invoiceLoading: invoiceLoading ?? this.invoiceLoading,
    paymentType: paymentType ?? this.paymentType,
    cashAmount: cashAmount ?? this.cashAmount,
    customer: clearCustomer ? null : customer ?? this.customer,
    salesman: clearSalesman ? null : salesman ?? this.salesman,
    manager: clearManager ? null : manager ?? this.manager,
    bankEntry: clearBankEntry ? null : bankEntry ?? this.bankEntry,
    printer: clearPrinter ? null : printer ?? this.printer,
    note: note ?? this.note,
    cartItems: cartItems ?? this.cartItems,
    invoiceDiscountPct: invoiceDiscountPct ?? this.invoiceDiscountPct,
    pointsToUse: pointsToUse ?? this.pointsToUse,
    branchDiscountPct: branchDiscountPct ?? this.branchDiscountPct,
    discountTiers: discountTiers ?? this.discountTiers,
    b1g1Offers: b1g1Offers ?? this.b1g1Offers,
    isSaving: isSaving ?? this.isSaving,
    error: clearError ? null : error ?? this.error,
    lastSavedInvoice: lastSavedInvoice ?? this.lastSavedInvoice,
  );
}

// ── Held invoices (hold / resume) ─────────────────────────────────────────

/// Cashier ne chalti invoice "hold" par rakhi — customer abhi aur shopping
/// kar raha hai. Stock reserve nahi hota; resume par dobara check hota hai.
class HeldInvoice {
  final String id;
  final DateTime heldAt;
  final SaleInvoiceState snapshot;

  const HeldInvoice({
    required this.id,
    required this.heldAt,
    required this.snapshot,
  });

  String get customerName => snapshot.customer?.name ?? 'Customer';
  int get totalQuantity => snapshot.totalQuantity;
  double get totalAmount => snapshot.totalAmount;
}

/// Sirf memory mein (page refresh/logout par saaf) — branch badalne ya logout
/// par provider dobara bannta hai, to doosre user ko purani holds nahi dikhtin.
class HeldInvoicesNotifier extends StateNotifier<List<HeldInvoice>> {
  HeldInvoicesNotifier() : super(const []);

  void add(HeldInvoice h) => state = [...state, h];
  void remove(String id) => state = state.where((h) => h.id != id).toList();
}

final heldInvoicesProvider =
    StateNotifierProvider<HeldInvoicesNotifier, List<HeldInvoice>>((ref) {
      ref.watch(currentBranchIdProvider);
      return HeldInvoicesNotifier();
    });

class SaleInvoiceNotifier extends StateNotifier<SaleInvoiceState> {
  final Ref _ref;
  final SaleInvoiceRepository _repo;
  final String _branchId;

  SaleInvoiceNotifier(this._ref, this._repo, this._branchId)
    : super(const SaleInvoiceState()) {
    _loadInvoiceNumber();
    _loadDefaultCustomer();
    _loadDefaultEmployees();
    _loadDiscountTiers();
    _loadBranchPrinter();
  }

  /// Printer ab dropdown se nahi chunna parta — branch ko jo printer
  /// "Assign Print" mein assign hua hai wahi khud lag jata hai.
  Future<void> _loadBranchPrinter() async {
    try {
      final list = await _ref.read(printersForSaleProvider.future);
      if (mounted && state.printer == null && list.isNotEmpty) {
        state = state.copyWith(printer: list.first);
      }
    } catch (_) {
      // Printer load na ho to bhi sale ho sakti hai (header ke bina).
    }
  }

  /// Head office ki "Sale Discount Tiers" — ek dafa load karke rakh lete
  /// hain taake cart badalne par [SaleInvoiceState.autoDiscount] turant
  /// recalculate ho sake, koi extra network call ki zaroorat nahi.
  Future<void> _loadDiscountTiers() async {
    try {
      final tiers = await _ref.read(saleDiscountTiersProvider.future);
      if (mounted) state = state.copyWith(discountTiers: tiers);
    } catch (_) {
      // Tiers load na hon to bhi invoice normal (bina auto discount) ban sakti hai.
    }
  }

  /// Admin ke offers badle (ya pehli dafa load hon) to cart dobara nikalo.
  void setB1g1Offers(List<B1g1OfferModel> offers) {
    if (!mounted) return;
    state = state.copyWith(b1g1Offers: offers);
    _setCart(state.cartItems);
  }

  /// Har cart change isi se — B1G1 free units har dafa naye sire se.
  void _setCart(List<SaleCartItem> items) {
    final results = computeB1g1([
      for (final i in items)
        (
          price: i.salePrice,
          quantity: i.quantity,
          productId: i.productId,
          variantKey: b1g1VariantKey(
            productId: i.productId,
            sizeId: i.sizeId,
            colorId: i.colorId,
            brandId: i.brandId,
            categoryId: i.categoryId,
            typeId: i.typeId,
          ),
          brandId: i.brandId,
          categoryId: i.categoryId,
        ),
    ], state.b1g1Offers);
    state = state.copyWith(
      cartItems: [
        for (var k = 0; k < items.length; k++)
          results[k].offerId == null
              ? items[k].copyWith(clearB1g1: true)
              : items[k].copyWith(
                  b1g1OfferId: results[k].offerId,
                  b1g1FreeQty: results[k].freeQty,
                ),
      ],
      clearError: true,
    );
    _syncDiscount();
  }

  /// Invoice par lagne wala % = admin ka branch % — magar B1G1 ya tier discount
  /// lage to 0 (dono stack nahi hote). Cart/tiers/branch % badalne par chalta hai.
  void _syncDiscount() {
    final target = state.manualDiscountLocked ? 0.0 : state.branchDiscountPct;
    if (state.invoiceDiscountPct != target) {
      state = state.copyWith(invoiceDiscountPct: target);
    }
  }

  /// Admin ne branch ka fixed % badla (ya pehli dafa load hua) — realtime.
  void setBranchDiscountPct(double pct) {
    if (!mounted) return;
    state = state.copyWith(branchDiscountPct: pct.clamp(0, 100).toDouble());
    _syncDiscount();
  }

  /// Admin ne tiers badle (realtime) — naye tiers lagao.
  void setDiscountTiers(List<SaleDiscountTierModel> tiers) {
    if (!mounted) return;
    state = state.copyWith(discountTiers: tiers);
    _syncDiscount();
  }

  /// Realtime — admin ne manager ki salary add/badli to state.manager abhi set
  /// (banner hatega aur Save enable). Cart / baqi invoice state nahi chhedi jati.
  void setManager(EmployeeLookupItem? manager) {
    if (!mounted) return;
    state = state.copyWith(manager: manager, clearManager: manager == null);
  }

  /// Manager branch se auto-resolve hota hai (koi dropdown nahi — cashier
  /// khud manager select nahi karta). Manager na milne par state.manager
  /// null rehta hai → UI banner dikhata hai aur Save disable.
  Future<void> _loadDefaultEmployees() async {
    try {
      final manager = await _ref.read(branchManagerProvider.future);
      if (mounted) {
        state = state.copyWith(manager: manager, clearManager: manager == null);
      }
    } catch (_) {}
  }

  Future<void> _loadInvoiceNumber() async {
    if (!mounted) return;
    state = state.copyWith(invoiceLoading: true);
    try {
      final number = await _repo.generateInvoiceNumber();
      if (mounted) {
        state = state.copyWith(invoiceNumber: number, invoiceLoading: false);
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          invoiceNumber: 'SAL-000001',
          invoiceLoading: false,
        );
      }
    }
  }

  /// Har naye invoice pe by default "Walk-in Customer" (branches ke darmiyan
  /// shared record) select kar deta hai — cashier chahe to dropdown se kisi
  /// aur customer par badal sakta hai.
  Future<void> _loadDefaultCustomer() async {
    try {
      final customers = await _ref.read(customersForSaleProvider.future);
      if (!mounted || state.customer != null) return;
      final walkIn = customers.where((c) => c.isWalkIn);
      if (walkIn.isNotEmpty) {
        state = state.copyWith(customer: walkIn.first);
      }
    } catch (_) {
      // Customer dropdown apna error khud dikha dega — default select
      // fail hone par bhi cashier manually customer chun sakta hai.
    }
  }

  void selectPaymentType(String type) => state = state.copyWith(
    paymentType: type,
    cashAmount: type == 'cash_card' ? state.cashAmount : 0,
  );

  void setCashAmount(double amount) =>
      state = state.copyWith(cashAmount: amount);

  void selectCustomer(CustomerModel? customer) {
    if (customer == null) {
      state = state.copyWith(clearCustomer: true, pointsToUse: 0);
    } else {
      state = state.copyWith(
        customer: customer,
        pointsToUse: customer.id == state.customer?.id ? null : 0,
      );
    }
  }

  void setPointsToUse(int points) =>
      state = state.copyWith(pointsToUse: max(points, 0));

  /// Customers list dobara load ho to selected customer ka taza balance lo.
  void refreshSelectedCustomer(List<CustomerModel> customers) {
    final fresh = customers
        .where((c) => c.id == state.customer?.id)
        .firstOrNull;
    if (fresh != null) state = state.copyWith(customer: fresh);
  }

  void selectSalesman(EmployeeLookupItem? emp) {
    if (emp == null) {
      state = state.copyWith(clearSalesman: true);
    } else {
      state = state.copyWith(salesman: emp);
    }
  }

  void selectBankEntry(BankEntryLookupItem? entry) {
    if (entry == null) {
      state = state.copyWith(clearBankEntry: true);
    } else {
      state = state.copyWith(bankEntry: entry);
    }
  }

  void setNote(String note) => state = state.copyWith(note: note);

  /// Requested quantity ko available stock (minus jo already cart mein hai)
  /// tak clamp karta hai — return value actual quantity jo add hui. B1G1
  /// ka free partner cashier khud add karta hai — koi auto add nahi.
  int addCartItem(BranchStockModel stock, {int quantity = 1}) =>
      _addStock(stock, quantity);

  int _addStock(BranchStockModel stock, int quantity) {
    final existing = state.cartItems.indexWhere(
      (c) => c.branchStockId == stock.id,
    );
    if (existing != -1) {
      final updated = List<SaleCartItem>.from(state.cartItems);
      final current = updated[existing];
      final maxAllowed = current.availableStock;
      final newQty = (current.quantity + quantity).clamp(
        1,
        maxAllowed <= 0 ? current.quantity : maxAllowed,
      );
      updated[existing] = current.copyWith(quantity: newQty);
      _setCart(updated);
      return newQty - current.quantity;
    }

    final cappedQty = stock.quantity <= 0
        ? 0
        : quantity.clamp(1, stock.quantity);
    if (cappedQty <= 0) return 0;

    final item = SaleCartItem(
      branchStockId: stock.id,
      barcode: stock.barcode,
      productId: stock.productId,
      productName: stock.productName ?? '',
      sizeId: stock.sizeId,
      sizeName: stock.sizeName ?? '',
      colorId: stock.colorId,
      colorName: stock.colorName ?? '',
      brandId: stock.brandId,
      brandName: stock.brandName ?? '',
      categoryId: stock.categoryId,
      categoryName: stock.categoryName ?? '',
      typeId: stock.typeId,
      typeName: stock.typeName ?? '',
      availableStock: stock.quantity,
      quantity: cappedQty,
      salePrice: stock.salePrice,
      purchasePrice: stock.purchasePrice,
      // Head office ka article discount (Stock Inventory se lagta hai).
      discountPct: stock.discount,
    );

    _setCart([...state.cartItems, item]);
    return cappedQty;
  }

  /// Seedha quantity set — koi B1G1 auto add/remove nahi.
  void _setQty(String branchStockId, int quantity) {
    if (quantity <= 0) {
      _setCart(
        state.cartItems.where((c) => c.branchStockId != branchStockId).toList(),
      );
      return;
    }
    _setCart(
      state.cartItems.map((i) {
        if (i.branchStockId != branchStockId) return i;
        // Stock <= 0 'unlimited' nahi hai — quantity badh nahi sakti.
        final capped = i.availableStock > 0
            ? quantity.clamp(1, i.availableStock)
            : (quantity < i.quantity ? quantity : i.quantity);
        return i.copyWith(quantity: capped);
      }).toList(),
    );
  }

  void updateItemQuantity(String branchStockId, int quantity) {
    _setQty(branchStockId, quantity);
  }

  void removeItem(String branchStockId) => updateItemQuantity(branchStockId, 0);

  /// Cart ki FREE row delete — sirf us line ke free units nikalte hain.
  void removeB1g1FreeUnits(String branchStockId) {
    final item = state.cartItems.where((c) => c.branchStockId == branchStockId);
    if (item.isEmpty) return;
    _setQty(branchStockId, item.first.quantity - item.first.b1g1FreeQty);
  }

  void clearCart() => _setCart(const []);

  /// Current state se payment legs banata hai — cash/card ek row, cash_card do rows.
  List<PaymentInput> _buildPayments() {
    switch (state.paymentType) {
      case 'card':
        return [
          PaymentInput(
            type: 'card',
            amount: state.totalAmount,
            bankEntryId: state.bankEntry?.id,
          ),
        ];
      case 'cash_card':
        return [
          PaymentInput(type: 'cash', amount: state.cashAmount),
          PaymentInput(
            type: 'card',
            amount: state.cardAmount,
            bankEntryId: state.bankEntry?.id,
          ),
        ];
      default:
        return [PaymentInput(type: 'cash', amount: state.totalAmount)];
    }
  }

  Future<String?> saveInvoice() async {
    if (state.cartItems.isEmpty) return 'Cart is empty';
    if (state.customer == null) return 'Select a customer';
    if (state.salesman == null) return 'Select a salesman';
    if (state.paymentType == 'card' && state.bankEntry == null) {
      return 'Select a bank account for card sale';
    }
    if (state.paymentType == 'cash_card') {
      if (state.bankEntry == null) {
        return 'Select a bank account for the card portion';
      }
      if (state.cashAmount <= 0 || state.cashAmount >= state.totalAmount) {
        return 'Enter a cash amount between 0 and the net amount';
      }
    }
    for (final item in state.cartItems) {
      if (item.quantity > item.availableStock) {
        return '${item.productName} — only ${item.availableStock} in stock';
      }
    }
    if (state.invoiceDiscount + state.autoDiscount > state.itemsTotal) {
      return 'Discount cannot exceed the items total';
    }

    // Har invoice ka commission/accountability kisi na kisi manager ke
    // against jana chahiye — branch me manager assign na ho (ya select na
    // kiya ho) to sale hi create nahi hone dete. UI upfront check + banner
    // dikhata hai; ye last-line guard hai.
    final manager = state.manager;
    if (manager == null) {
      return 'Select a manager for this invoice. If none is listed, add a manager for this branch under Employees.';
    }

    state = state.copyWith(isSaving: true, clearError: true);

    // Cashier hamesha logged-in user hi hota hai — koi dropdown/selection nahi.
    final cashierId = _ref.read(authProvider).user?.id;
    final managerCommissionPercent = manager.commissionPercent;
    final managerCommissionAmount = roundMoney(
      state.totalAmount * managerCommissionPercent / 100,
    );
    final salesmanCommissionPercent = state.salesman?.commissionPercent ?? 0;
    final salesmanCommissionAmount = roundMoney(
      state.totalAmount * salesmanCommissionPercent / 100,
    );

    Future<SaleInvoiceModel> attemptSave(String number) =>
        _repo.saveSaleInvoice(
          invoiceNumber: number,
          branchId: _branchId,
          printerId: state.printer?.id,
          cashierId: cashierId,
          customerId: state.customer!.id,
          salesmanId: state.salesman?.id,
          managerId: manager.id,
          subtotal: state.subtotal,
          totalDiscount: state.totalDiscount,
          // Manual invoice discount + head office ka automatic sale-tier
          // discount + loyalty points — sab ek hi column mein save hote hain.
          invoiceDiscount: roundMoney(
            state.invoiceDiscount + state.autoDiscount + state.pointsDiscount,
          ),
          pointsRedeemed: state.pointsRedeemed,
          totalAmount: roundMoney(state.totalAmount),
          salesmanCommissionPercent: salesmanCommissionPercent,
          salesmanCommissionAmount: salesmanCommissionAmount,
          managerCommissionPercent: managerCommissionPercent,
          managerCommissionAmount: managerCommissionAmount,
          note: state.note.trim().isEmpty ? null : state.note.trim(),
          cartItems: state.cartItems,
          payments: _buildPayments(),
        );

    try {
      final saved = await attemptSave(state.invoiceNumber);
      final counterName = await _repo.getCounterName(saved.id);
      _refreshSoldStockRows();
      _refreshCustomers();
      if (mounted) {
        state = state.copyWith(
          isSaving: false,
          lastSavedInvoice: _withReceiptDetails(saved, counterName),
        );
      }
      return null;
    } catch (e) {
      final errMsg = friendlyError(e);
      if (errMsg.contains('duplicate') || errMsg.contains('23505')) {
        try {
          final retryNumber = await _repo.generateInvoiceNumber();
          final saved = await attemptSave(retryNumber);
          final counterName = await _repo.getCounterName(saved.id);
          _refreshSoldStockRows();
          _refreshCustomers();
          if (mounted) {
            state = state.copyWith(
              isSaving: false,
              invoiceNumber: retryNumber,
              lastSavedInvoice: _withReceiptDetails(saved, counterName),
            );
          }
          return null;
        } catch (e2) {
          if (mounted) {
            state = state.copyWith(isSaving: false, error: e2.toString());
          }
          return e2.toString();
        }
      }
      if (mounted) state = state.copyWith(isSaving: false, error: errMsg);
      return errMsg;
    }
  }

  /// After a sale only the sold rows are re-read (by id) — never the whole
  /// branch stock. Realtime also delivers these rows; merging is idempotent.
  void _refreshSoldStockRows() {
    final ids = state.cartItems.map((e) => e.branchStockId).toList();
    unawaited(_ref.read(branchStockCacheProvider.notifier).refreshRows(ids));
  }

  /// Sale ke baad DB customer ke loyalty points badal deta hai — customers
  /// list aur sale-screen ki customer list dobara load karwao taake naye
  /// points foran nazar aayein.
  void _refreshCustomers() {
    _ref.invalidate(customerProvider);
    _ref.invalidate(customersForSaleProvider);
  }

  /// [saved] header ko (items ke bagair) cart items + payment se enrich
  /// karta hai — print receipt ke liye extra DB round-trip nahi chahiye.
  SaleInvoiceModel _withReceiptDetails(
    SaleInvoiceModel saved,
    String? counterName,
  ) {
    final items = state.cartItems
        .map(
          (c) => SaleInvoiceItemModel(
            id: '',
            saleInvoiceId: saved.id,
            branchStockId: c.branchStockId,
            productId: c.productId,
            sizeId: c.sizeId,
            colorId: c.colorId,
            brandId: c.brandId,
            categoryId: c.categoryId,
            typeId: c.typeId,
            barcode: c.barcode,
            quantity: c.quantity,
            salePrice: c.salePrice,
            purchasePrice: c.purchasePrice,
            discountPct: c.discountPct,
            discount: c.discountAmount * c.quantity + c.b1g1Discount,
            totalPrice: c.lineTotal,
            isB1g1: c.isB1g1,
            b1g1FreeQty: c.b1g1FreeQty,
            productName: c.productName,
            sizeName: c.sizeName,
            colorName: c.colorName,
            brandName: c.brandName,
            categoryName: c.categoryName,
            typeName: c.typeName,
          ),
        )
        .toList();

    final payments = _buildPayments()
        .map(
          (p) => SaleInvoicePaymentModel(
            id: '',
            saleInvoiceId: saved.id,
            branchId: _branchId,
            bankEntryId: p.bankEntryId,
            paymentType: p.type,
            amount: p.amount,
            createdAt: saved.createdAt,
          ),
        )
        .toList();

    return SaleInvoiceModel(
      id: saved.id,
      invoiceNumber: saved.invoiceNumber,
      branchId: saved.branchId,
      printerId: saved.printerId,
      cashierId: saved.cashierId,
      customerId: saved.customerId,
      customerName: state.customer?.name,
      salesmanId: saved.salesmanId,
      counterName: counterName,
      salesmanName: state.salesman?.name,
      managerId: saved.managerId,
      managerName: saved.managerName,
      subtotal: saved.subtotal,
      totalDiscount: saved.totalDiscount,
      invoiceDiscount: saved.invoiceDiscount,
      pointsRedeemed: saved.pointsRedeemed,
      totalAmount: saved.totalAmount,
      salesmanCommissionPercent: saved.salesmanCommissionPercent,
      salesmanCommissionAmount: saved.salesmanCommissionAmount,
      managerCommissionPercent: saved.managerCommissionPercent,
      managerCommissionAmount: saved.managerCommissionAmount,
      note: saved.note,
      createdAt: saved.createdAt,
      items: items,
      payments: payments,
    );
  }

  // ── Hold / resume ───────────────────────────────────────────────────────

  HeldInvoice _snapshotCurrent() => HeldInvoice(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    heldAt: DateTime.now(),
    snapshot: state.copyWith(
      cartItems: [for (final i in state.cartItems) i.copyWith()],
    ),
  );

  /// Chalti invoice hold par rakh kar naya khali invoice shuru. Cart khali ho
  /// ya save ho raha ho to false.
  Future<bool> holdInvoice() async {
    if (state.cartItems.isEmpty || state.isSaving) return false;
    _ref.read(heldInvoicesProvider.notifier).add(_snapshotCurrent());
    await resetInvoice();
    return true;
  }

  /// Held invoice wapas kholo. Chalti invoice mein items hon to wo khud hold
  /// ho jati hai (swap). Stock dobara check hota hai — return value mein jo
  /// items hataye/kam kiye gaye unka message (null = sab theek).
  Future<String?> resumeHeld(String heldId) async {
    final held = _ref
        .read(heldInvoicesProvider)
        .where((h) => h.id == heldId)
        .firstOrNull;
    if (held == null) return 'Held invoice not found';
    if (state.isSaving) return 'Invoice is being saved — try again in a moment';

    final heldNotifier = _ref.read(heldInvoicesProvider.notifier);
    heldNotifier.remove(heldId);
    if (state.cartItems.isNotEmpty) heldNotifier.add(_snapshotCurrent());

    final snap = held.snapshot;
    final stockList = _ref.read(branchStockCacheProvider.notifier).currentRows;
    final byId = {for (final s in stockList) s.id: s};
    final kept = <SaleCartItem>[];
    final notes = <String>[];
    for (final item in snap.cartItems) {
      if (stockList.isEmpty) {
        kept.add(item.copyWith());
        continue;
      }
      final stock = byId[item.branchStockId];
      if (stock == null || stock.quantity <= 0) {
        notes.add('${item.productName} is out of stock — removed');
        continue;
      }
      final qty = item.quantity > stock.quantity
          ? stock.quantity
          : item.quantity;
      if (qty < item.quantity) {
        notes.add(
          '${item.productName}: only ${stock.quantity} left — quantity reduced',
        );
      }
      if (stock.salePrice != item.salePrice) {
        notes.add('${item.productName}: price has changed (new price applied)');
      }
      kept.add(
        item.copyWith(
          quantity: qty,
          availableStock: stock.quantity,
          salePrice: stock.salePrice,
        ),
      );
    }

    state = state.copyWith(
      customer: snap.customer,
      pointsToUse: snap.pointsToUse,
      salesman: snap.salesman,
      bankEntry: snap.bankEntry,
      printer: snap.printer,
      paymentType: snap.paymentType,
      cashAmount: snap.cashAmount,
      note: snap.note,
    );
    _setCart(kept);
    return notes.isEmpty ? null : notes.join('\n');
  }

  void discardHeld(String heldId) =>
      _ref.read(heldInvoicesProvider.notifier).remove(heldId);

  Future<void> resetInvoice() async {
    if (!mounted) return;
    // Tiers aur B1G1 offers naye invoice par bhi wahi rehte hain.
    state = SaleInvoiceState(
      invoiceLoading: true,
      discountTiers: state.discountTiers,
      b1g1Offers: state.b1g1Offers,
      branchDiscountPct: state.branchDiscountPct,
    );
    await _loadInvoiceNumber();
    await _loadDefaultCustomer();
    await _loadDefaultEmployees();
    await _loadBranchPrinter();
  }
}

final saleInvoiceProvider =
    StateNotifierProvider<SaleInvoiceNotifier, SaleInvoiceState>((ref) {
      final notifier = SaleInvoiceNotifier(
        ref,
        ref.read(saleInvoiceRepositoryProvider),
        ref.watch(currentBranchIdProvider),
      );
      // Manager ki salary Employees mein add/badle (realtime) to Save turant
      // enable — page refresh ki zaroorat nahi.
      ref.listen<AsyncValue<EmployeeLookupItem?>>(branchManagerProvider, (
        _,
        next,
      ) {
        if (next.hasValue) notifier.setManager(next.value);
      });
      ref.listen(customersForSaleProvider, (_, next) {
        final list = next.value;
        if (list != null) notifier.refreshSelectedCustomer(list);
      });
      // Admin ke B1G1 offers — load hote hi aur realtime badalne par.
      // Admin ka branch fixed % — load hote hi aur badalne par (realtime).
      ref.listen(
        currentBranchMaxInvoiceDiscountPctProvider,
        (_, next) => notifier.setBranchDiscountPct(next.value ?? 0),
        fireImmediately: true,
      );
      // Admin ke discount tiers — badalte hi (realtime) naye tiers lagao.
      ref.listen(saleDiscountTiersProvider, (_, next) {
        final tiers = next.value;
        if (tiers != null) notifier.setDiscountTiers(tiers);
      });
      ref.listen(
        runningB1g1OffersProvider,
        (_, next) => notifier.setB1g1Offers(next.value ?? const []),
        fireImmediately: true,
      );
      return notifier;
    });
