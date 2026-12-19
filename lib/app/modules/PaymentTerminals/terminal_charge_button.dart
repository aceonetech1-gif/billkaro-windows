// "Charge on card machine" button for the billing screen's payment section.
// Hidden until the outlet has at least one active card machine.
//
// Shared file: identical copy lives in billkaro-app and billkaro_windows.
import 'package:billkaro/app/modules/PaymentTerminals/payment_terminal_service.dart';
import 'package:billkaro/app/modules/PaymentTerminals/terminal_charge_dialog.dart';
import 'package:billkaro/config/config.dart';

class TerminalChargeButton extends StatefulWidget {
  const TerminalChargeButton({
    super.key,
    required this.amount,
    required this.onPaid,
    this.paidInfo,
    this.orderRef,
  });

  /// Current bill total (read when tapped).
  final double Function() amount;
  final void Function(TerminalPayment payment) onPaid;

  /// `orderDetails['terminalPayment']` when this bill was already paid.
  final Map? paidInfo;
  final String? Function()? orderRef;

  @override
  State<TerminalChargeButton> createState() => _TerminalChargeButtonState();
}

class _TerminalChargeButtonState extends State<TerminalChargeButton> {
  final _svc = PaymentTerminalService.instance;

  @override
  void initState() {
    super.initState();
    if (_svc.terminals.isEmpty) _svc.refreshQuietly();
  }

  Future<void> _charge() async {
    final amount = widget.amount();
    if (amount < 1) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Add items before charging the card machine')),
      );
      return;
    }
    final paid = await showTerminalChargeDialog(
      context,
      amount: amount,
      orderRef: widget.orderRef?.call(),
    );
    if (paid != null) widget.onPaid(paid);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_svc.activeTerminals.isEmpty) return const SizedBox.shrink();
      final info = widget.paidInfo;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: info != null
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColor.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColor.success.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_rounded, color: AppColor.success, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Paid on card machine'
                        '${info['cardLast4'] != null ? ' · •••• ${info['cardLast4']}' : ''}'
                        '${info['approvalCode'] != null ? ' · Appr ${info['approvalCode']}' : ''}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColor.success,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : OutlinedButton.icon(
                onPressed: _charge,
                icon: const Icon(Icons.credit_card_rounded, size: 18),
                label: const Text('Charge on card machine'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 40),
                  foregroundColor: AppColor.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
      );
    });
  }
}
