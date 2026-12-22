import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ek employee ka selected date range ka sale summary + contact.
class EmployeeDetail {
  final String email;
  final String phone;
  final bool isActive;
  final int invoices;
  final int pairs;
  final double saleAmount;
  final double commissionEarned;

  const EmployeeDetail({
    this.email = '',
    this.phone = '',
    this.isActive = true,
    this.invoices = 0,
    this.pairs = 0,
    this.saleAmount = 0,
    this.commissionEarned = 0,
  });
}

/// [employeeSalaryId] employee_salary.id hai (invoices ka salesman_id/manager_id
/// isi ko point karta hai), [userId] contact lookup ke liye.
typedef EmployeeDetailKey = ({
  String userId,
  String employeeSalaryId,
  String branchId,
  DateTime from,
  DateTime to,
});

/// [from] ka din shuru se [to] ka din khatam tak (inclusive) — UTC iso.
String rangeStartIso(DateTime from) =>
    DateTime(from.year, from.month, from.day).toUtc().toIso8601String();
String rangeEndIso(DateTime to) => DateTime(
  to.year,
  to.month,
  to.day,
).add(const Duration(days: 1)).toUtc().toIso8601String();

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

final employeeDetailProvider = FutureProvider.autoDispose
    .family<EmployeeDetail, EmployeeDetailKey>((ref, key) async {
      final client = Supabase.instance.client;
      final uid = key.employeeSalaryId;

      final user = await client
          .from('users')
          .select('email, phone_number, is_active')
          .eq('id', key.userId)
          .maybeSingle();

      final rows = await client
          .from('sale_invoices')
          .select(
            'total_amount, salesman_id, manager_id, cashier_id, '
            'salesman_commission_amount, manager_commission_amount, '
            'sale_invoice_items(quantity)',
          )
          .eq('branch_id', key.branchId)
          .gte('created_at', rangeStartIso(key.from))
          .lt('created_at', rangeEndIso(key.to))
          .or('salesman_id.eq.$uid,manager_id.eq.$uid');

      var pairs = 0;
      var amount = 0.0;
      var commission = 0.0;
      for (final r in rows as List) {
        amount += _d(r['total_amount']);
        if (r['salesman_id'] == uid)
          commission += _d(r['salesman_commission_amount']);
        if (r['manager_id'] == uid)
          commission += _d(r['manager_commission_amount']);
        for (final i in (r['sale_invoice_items'] as List? ?? const [])) {
          pairs += (i['quantity'] as num?)?.toInt() ?? 0;
        }
      }

      return EmployeeDetail(
        email: user?['email']?.toString() ?? '',
        phone: user?['phone_number']?.toString() ?? '',
        isActive: user?['is_active'] as bool? ?? true,
        invoices: rows.length,
        pairs: pairs,
        saleAmount: amount,
        commissionEarned: commission,
      );
    });

typedef EmployeeRangeKey = ({String branchId, DateTime from, DateTime to});
typedef EmployeeRangeTotals = ({double sales, double returns});

/// Selected date range ke liye branch ke har employee_salary id ka
/// sale / return total — DB triggers (total_sales / total_sales_return) ke
/// qawaid ke mutabiq: invoice salesman + manager dono ko, return salesman +
/// original invoice ke manager ko, exchange difference salesman ko.
final employeeRangeTotalsProvider = FutureProvider.autoDispose
    .family<Map<String, EmployeeRangeTotals>, EmployeeRangeKey>((
      ref,
      key,
    ) async {
      final client = Supabase.instance.client;
      final start = rangeStartIso(key.from);
      final end = rangeEndIso(key.to);
      final sales = <String, double>{};
      final returns = <String, double>{};
      void add(Map<String, double> m, dynamic id, double v) {
        if (id == null) return;
        m[id.toString()] = (m[id.toString()] ?? 0) + v;
      }

      final invoices = await client
          .from('sale_invoices')
          .select('salesman_id, manager_id, total_amount')
          .eq('branch_id', key.branchId)
          .gte('created_at', start)
          .lt('created_at', end);
      for (final r in invoices as List) {
        final amt = _d(r['total_amount']);
        add(sales, r['salesman_id'], amt);
        add(sales, r['manager_id'], amt);
      }

      final exchanges = await client
          .from('sale_exchanges')
          .select('salesman_id, difference_amount')
          .eq('branch_id', key.branchId)
          .gte('created_at', start)
          .lt('created_at', end);
      for (final r in exchanges as List) {
        add(sales, r['salesman_id'], _d(r['difference_amount']));
      }

      final rets = await client
          .from('sale_returns')
          .select('salesman_id, original_invoice_id, total_amount')
          .eq('branch_id', key.branchId)
          .gte('created_at', start)
          .lt('created_at', end);
      final origIds = <String>{
        for (final r in rets as List)
          if (r['original_invoice_id'] != null)
            r['original_invoice_id'].toString(),
      };
      final managerOf = <String, String?>{};
      if (origIds.isNotEmpty) {
        final orig = await client
            .from('sale_invoices')
            .select('id, manager_id')
            .inFilter('id', origIds.toList());
        for (final o in orig as List) {
          managerOf[o['id'].toString()] = o['manager_id']?.toString();
        }
      }
      for (final r in rets) {
        final amt = _d(r['total_amount']);
        add(returns, r['salesman_id'], amt);
        final oid = r['original_invoice_id']?.toString();
        if (oid != null) add(returns, managerOf[oid], amt);
      }

      return {
        for (final id in {...sales.keys, ...returns.keys})
          id: (sales: sales[id] ?? 0, returns: returns[id] ?? 0),
      };
    });
