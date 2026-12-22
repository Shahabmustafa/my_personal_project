import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../sale_invoice/data/model/sale_invoice_model.dart';
import '../../../sale_invoice/presentation/screens/sale_invoices_list_screen.dart';
import '../provider/sale_exchange_provider.dart';
import 'sale_exchange_screen.dart';

/// Exchange ka entry point — sab branches ki invoices, ek din ki (default
/// aaj, date filter se badal sakte hain). Har row par "Exchange" action hai;
/// tap hone par invoice ki detail load hoti hai aur exchange form isi page
/// ke andar khulta hai (sidebar dikhta rehta hai).
class SaleExchangeInvoicePickerScreen extends ConsumerStatefulWidget {
  const SaleExchangeInvoicePickerScreen({super.key});

  @override
  ConsumerState<SaleExchangeInvoicePickerScreen> createState() =>
      _SaleExchangeInvoicePickerScreenState();
}

class _SaleExchangeInvoicePickerScreenState
    extends ConsumerState<SaleExchangeInvoicePickerScreen> {
  bool _exchanging = false;

  Future<void> _startExchange(SaleInvoiceModel invoice) async {
    await ref
        .read(saleExchangeProvider.notifier)
        .selectOriginalInvoice(invoice);
    if (!mounted) return;
    setState(() => _exchanging = true);
  }

  void _startNoInvoice() {
    ref.read(saleExchangeProvider.notifier).startNoInvoiceExchange();
    setState(() => _exchanging = true);
  }

  void _close() {
    ref.read(saleExchangeProvider.notifier).resetExchange();
    if (mounted) setState(() => _exchanging = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_exchanging) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back to invoices',
                  onPressed: _close,
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 4),
                const Text(
                  'Sale Exchange',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          Expanded(child: SaleExchangeScreen(onClose: _close)),
        ],
      );
    }
    return SaleInvoicesListScreen(
      showNewInvoiceButton: false,
      allBranchesByDate: true,
      onExchangeTap: _startExchange,
      // Customer ke paas invoice na ho (sirf manager).
      headerAction: (ref.watch(authProvider).user?.isManager ?? false)
          ? FilledButton.icon(
              onPressed: _startNoInvoice,
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Exchange Without Invoice'),
            )
          : null,
    );
  }
}
