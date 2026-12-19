// Settings → Hardware → Card machines: add / edit / remove card machines.
//
// Shared file: identical copy lives in billkaro-app and billkaro_windows.
import 'package:billkaro/app/modules/PaymentTerminals/payment_terminal_service.dart';
import 'package:billkaro/config/config.dart';

Future<void> showPaymentTerminalsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const PaymentTerminalsDialog(),
  );
}

class PaymentTerminalsDialog extends StatefulWidget {
  const PaymentTerminalsDialog({super.key});

  @override
  State<PaymentTerminalsDialog> createState() => _PaymentTerminalsDialogState();
}

class _PaymentTerminalsDialogState extends State<PaymentTerminalsDialog> {
  final _svc = PaymentTerminalService.instance;
  bool _loading = true;
  String? _error;
  List<PaymentTerminal> _items = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _items = await _svc.loadTerminals();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit([PaymentTerminal? t]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TerminalForm(existing: t),
    );
    if (saved == true) _reload();
  }

  Future<void> _check(PaymentTerminal t) async {
    try {
      final msg = await _svc.check(t.id);
      _snack(msg);
    } catch (e) {
      _snack('$e', error: true);
    }
  }

  Future<void> _delete(PaymentTerminal t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove card machine?'),
        content: Text('"${t.name}" and its saved keys will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColor.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _svc.remove(t.id);
      _reload();
    } catch (e) {
      _snack('$e', error: true);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? AppColor.error : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Card machines'),
      content: SizedBox(
        width: 520,
        child: _loading
            ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
            : _error != null
            ? Text(_error!, style: TextStyle(color: AppColor.error))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Connect Pine Labs, Paytm EDC or PhonePe POS machines so the '
                    'bill amount is sent to the machine automatically.',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  if (_items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('No card machines yet.', textAlign: TextAlign.center),
                    ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final t in _items)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.point_of_sale_rounded,
                                color: t.isActive ? AppColor.primary : Colors.grey,
                              ),
                              title: Text(t.name),
                              subtitle: Text([
                                t.providerLabel,
                                switch (t.environment) {
                                  'mock' => 'Test (mock)',
                                  'sandbox' => 'Sandbox',
                                  _ => 'Live',
                                },
                                if (t.isDefault) 'Default',
                                if (!t.isActive) 'Off',
                              ].join(' · ')),
                              onTap: () => _edit(t),
                              trailing: PopupMenuButton<String>(
                                onSelected: (v) {
                                  if (v == 'edit') _edit(t);
                                  if (v == 'check') _check(t);
                                  if (v == 'delete') _delete(t);
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(value: 'check', child: Text('Check setup')),
                                  PopupMenuItem(value: 'delete', child: Text('Remove')),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        FilledButton.icon(
          onPressed: _loading ? null : () => _edit(),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add machine'),
        ),
      ],
    );
  }
}

class _TerminalForm extends StatefulWidget {
  const _TerminalForm({this.existing});
  final PaymentTerminal? existing;

  @override
  State<_TerminalForm> createState() => _TerminalFormState();
}

class _TerminalFormState extends State<_TerminalForm> {
  final _svc = PaymentTerminalService.instance;
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final Map<String, TextEditingController> _fields = {};

  List<TerminalProviderInfo> _providers = [];
  String _provider = 'pinelabs';
  String _env = 'mock';
  bool _active = true;
  bool _default = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    if (t != null) {
      _name.text = t.name;
      _provider = t.provider;
      _env = t.environment;
      _active = t.isActive;
      _default = t.isDefault;
    }
    _loadProviders();
  }

  @override
  void dispose() {
    _name.dispose();
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadProviders() async {
    try {
      _providers = await _svc.providers();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  TerminalProviderInfo? get _info => _providers.firstWhereOrNull((p) => p.id == _provider);

  TextEditingController _ctl(TerminalField f) => _fields.putIfAbsent('$_provider.${f.key}', () {
    final c = TextEditingController();
    if (!f.secret) c.text = widget.existing?.config[f.key] ?? '';
    return c;
  });

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final info = _info;
    if (info == null) return;
    final config = <String, String>{};
    final secrets = <String, String>{};
    for (final f in info.fields) {
      final v = _ctl(f).text.trim();
      if (f.secret) {
        if (v.isNotEmpty) secrets[f.key] = v; // blank = keep saved value
      } else {
        config[f.key] = v;
      }
    }
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'environment': _env,
      'config': config,
      if (secrets.isNotEmpty) 'secrets': secrets,
      'isActive': _active,
      'isDefault': _default,
      if (!_isEdit) 'provider': _provider,
    };
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isEdit) {
        await _svc.update(widget.existing!.id, body);
      } else {
        await _svc.create(body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(_isEdit ? 'Edit card machine' : 'Add card machine'),
      content: SizedBox(
        width: 480,
        child: _loading
            ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _providers.any((p) => p.id == _provider) ? _provider : null,
                        decoration: _dec('Provider'),
                        items: [
                          for (final p in _providers)
                            DropdownMenuItem(value: p.id, child: Text(p.name)),
                        ],
                        onChanged: _isEdit ? null : (v) => setState(() => _provider = v ?? _provider),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _name,
                        decoration: _dec('Name (e.g. Counter 1)'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
                      ),
                      const SizedBox(height: 12),
                      const Text('Mode', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'mock', label: Text('Test (mock)')),
                          ButtonSegment(value: 'sandbox', label: Text('Sandbox')),
                          ButtonSegment(value: 'production', label: Text('Live')),
                        ],
                        selected: {_env},
                        onSelectionChanged: (s) => setState(() => _env = s.first),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        switch (_env) {
                          'mock' => 'No real machine needed: charges approve after ~6 s. Amount ending in .13 is declined.',
                          'sandbox' => "Uses the provider's test servers and a test machine.",
                          _ => 'Real payments on the real machine.',
                        },
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      const SizedBox(height: 12),
                      if (info != null)
                        for (final f in info.fields) ...[
                          TextFormField(
                            controller: _ctl(f),
                            obscureText: f.secret,
                            decoration: _dec(
                              f.label + (f.required ? ' *' : ''),
                              hint: f.secret && (widget.existing?.secretsSet.contains(f.key) ?? false)
                                  ? 'Saved – leave blank to keep'
                                  : f.hint,
                            ),
                            validator: (v) {
                              if (_env == 'mock' || !f.required) return null;
                              final saved = f.secret &&
                                  (widget.existing?.secretsSet.contains(f.key) ?? false);
                              return (v ?? '').trim().isEmpty && !saved ? 'Required' : null;
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Turned on'),
                        value: _active,
                        onChanged: (v) => setState(() => _active = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Default machine'),
                        value: _default,
                        onChanged: (v) => setState(() => _default = v),
                      ),
                      if (_error != null)
                        Text(_error!, style: TextStyle(color: AppColor.error)),
                    ],
                  ),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _loading ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    border: const OutlineInputBorder(),
    isDense: true,
  );
}
