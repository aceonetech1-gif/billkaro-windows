// "Charge on card machine" dialog: pushes the bill amount to a Pine Labs /
// Paytm / PhonePe machine and waits for the customer to pay.
//
// Shared file: identical copy lives in billkaro-app and billkaro_windows.
import 'dart:async';

import 'package:billkaro/app/modules/PaymentTerminals/payment_terminal_service.dart';
import 'package:billkaro/config/config.dart';

/// Opens the dialog. Returns the approved payment, or null if not paid.
Future<TerminalPayment?> showTerminalChargeDialog(
  BuildContext context, {
  required double amount,
  String? orderRef,
}) {
  return showDialog<TerminalPayment>(
    context: context,
    barrierDismissible: false,
    builder: (_) => TerminalChargeDialog(amount: amount, orderRef: orderRef),
  );
}

class TerminalChargeDialog extends StatefulWidget {
  const TerminalChargeDialog({super.key, required this.amount, this.orderRef});

  final double amount;
  final String? orderRef;

  @override
  State<TerminalChargeDialog> createState() => _TerminalChargeDialogState();
}

enum _Stage { loading, pick, waiting, manual, done, failed }

class _TerminalChargeDialogState extends State<TerminalChargeDialog> {
  final _svc = PaymentTerminalService.instance;
  static const _pollEvery = Duration(seconds: 3);
  static const _giveUpAfter = Duration(minutes: 4);

  _Stage _stage = _Stage.loading;
  List<PaymentTerminal> _terminals = [];
  PaymentTerminal? _selected;
  String _mode = 'any';
  TerminalPayment? _payment;
  String? _error;
  Timer? _poll;
  DateTime? _startedAt;
  bool _busy = false;

  final _approval = TextEditingController();
  final _last4 = TextEditingController();
  String _manualMode = 'card';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _approval.dispose();
    _last4.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final all = await _svc.loadTerminals();
      _terminals = all.where((t) => t.isActive).toList();
      _selected = _terminals.firstWhereOrNull((t) => t.isDefault) ??
          _terminals.firstOrNull;
      setState(() => _stage = _Stage.pick);
    } catch (e) {
      setState(() {
        _error = '$e';
        _stage = _Stage.failed;
      });
    }
  }

  Future<void> _start() async {
    final t = _selected;
    if (t == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await _svc.charge(
        t.id,
        amount: widget.amount,
        orderRef: widget.orderRef,
        paymentMode: _mode,
      );
      _payment = p;
      _startedAt = DateTime.now();
      if (!p.isPending) {
        _finish(p);
      } else if (t.provider == 'manual' && t.environment != 'mock') {
        setState(() => _stage = _Stage.manual);
      } else {
        setState(() => _stage = _Stage.waiting);
        _poll = Timer.periodic(_pollEvery, (_) => _tick());
      }
    } catch (e) {
      setState(() {
        _error = '$e';
        _stage = _Stage.failed;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _ticking = false;
  Future<void> _tick() async {
    if (_ticking || _payment == null) return;
    _ticking = true;
    try {
      final p = await _svc.status(_payment!.id);
      if (!mounted) return;
      _payment = p;
      if (!p.isPending) {
        _finish(p);
      } else if (DateTime.now().difference(_startedAt!) > _giveUpAfter) {
        _poll?.cancel();
        setState(() {
          _error = 'No response from the machine. Check it, then cancel or retry.';
        });
      } else {
        setState(() {});
      }
    } catch (_) {
      // Network blip: keep polling.
    } finally {
      _ticking = false;
    }
  }

  void _finish(TerminalPayment p) {
    _poll?.cancel();
    setState(() {
      _payment = p;
      _stage = p.isSuccess ? _Stage.done : _Stage.failed;
      _error = p.isSuccess ? null : (p.message ?? 'Payment ${p.status}');
    });
    if (p.isSuccess) {
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) Navigator.of(context).pop(p);
      });
    }
  }

  Future<void> _cancel() async {
    final p = _payment;
    if (p == null || !p.isPending) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _svc.cancel(p.id);
      if (!mounted) return;
      if (r.isPending) {
        setState(() => _error = r.message ?? 'Cancel on the machine itself.');
      } else {
        _poll?.cancel();
        Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmManual() async {
    final code = _approval.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Enter the approval code from the charge slip');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await _svc.confirmManual(
        _payment!.id,
        approvalCode: code,
        paymentMode: _manualMode,
        cardLast4: _last4.text.trim(),
      );
      _finish(p);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 0),
      title: Row(
        children: [
          Icon(Icons.credit_card_rounded, color: AppColor.primary),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Charge on card machine',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          if (_stage == _Stage.pick || _stage == _Stage.failed || _stage == _Stage.loading)
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            Center(
              child: Text(
                '₹${widget.amount.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 14),
            ..._body(),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: AppColor.error, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: _actions(),
    );
  }

  List<Widget> _body() {
    switch (_stage) {
      case _Stage.loading:
        return const [Center(child: CircularProgressIndicator())];
      case _Stage.pick:
        if (_terminals.isEmpty) {
          return const [
            Text(
              'No card machine is set up for this outlet.\n'
              'Add one in Settings → Hardware → Card machines.',
              textAlign: TextAlign.center,
            ),
          ];
        }
        return [
          if (_terminals.length > 1)
            DropdownButtonFormField<PaymentTerminal>(
              initialValue: _selected,
              decoration: const InputDecoration(
                labelText: 'Machine',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final t in _terminals)
                  DropdownMenuItem(value: t, child: Text('${t.name} · ${t.providerLabel}')),
              ],
              onChanged: (t) => setState(() => _selected = t),
            )
          else
            Text(
              '${_selected!.name} · ${_selected!.providerLabel}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          if (_selected?.environment == 'mock') ...[
            const SizedBox(height: 6),
            const Text('Test (mock) mode – no real money is charged',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.orange)),
          ],
          if (_selected?.provider != 'manual') ...[
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'any', label: Text('Any')),
                ButtonSegment(value: 'card', label: Text('Card')),
                ButtonSegment(value: 'upi', label: Text('UPI QR')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
          ],
        ];
      case _Stage.waiting:
        return [
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 14),
          Text(
            _payment?.message ?? 'Ask the customer to tap / insert card or scan the QR on the machine.',
            textAlign: TextAlign.center,
          ),
        ];
      case _Stage.manual:
        return [
          const Text(
            'Take the payment on the machine, then enter the approval code from the slip.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _approval,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Approval code',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'card', label: Text('Card')),
                    ButtonSegment(value: 'upi', label: Text('UPI')),
                  ],
                  selected: {_manualMode},
                  onSelectionChanged: (s) => setState(() => _manualMode = s.first),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _last4,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Last 4',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ];
      case _Stage.done:
        final p = _payment!;
        return [
          Icon(Icons.check_circle_rounded, color: AppColor.success, size: 56),
          const SizedBox(height: 8),
          Text(
            'Payment approved'
            '${p.cardLast4 != null ? ' · •••• ${p.cardLast4}' : ''}'
            '${p.approvalCode != null ? '\nApproval ${p.approvalCode}' : ''}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ];
      case _Stage.failed:
        return [Icon(Icons.error_outline_rounded, color: AppColor.error, size: 48)];
    }
  }

  List<Widget> _actions() {
    switch (_stage) {
      case _Stage.pick:
        return [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
          if (_terminals.isNotEmpty)
            FilledButton.icon(
              onPressed: _busy || _selected == null ? null : _start,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_to_mobile_rounded),
              label: const Text('Send to machine'),
            ),
        ];
      case _Stage.waiting:
        return [
          TextButton(onPressed: _busy ? null : _cancel, child: const Text('Cancel payment')),
        ];
      case _Stage.manual:
        return [
          TextButton(onPressed: _busy ? null : _cancel, child: const Text('Cancel')),
          FilledButton(onPressed: _busy ? null : _confirmManual, child: const Text('Confirm paid')),
        ];
      case _Stage.failed:
        return [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
          if (_terminals.isNotEmpty)
            FilledButton(
              onPressed: () => setState(() {
                _stage = _Stage.pick;
                _payment = null;
                _error = null;
              }),
              child: const Text('Try again'),
            ),
        ];
      case _Stage.loading:
      case _Stage.done:
        return const [];
    }
  }
}
