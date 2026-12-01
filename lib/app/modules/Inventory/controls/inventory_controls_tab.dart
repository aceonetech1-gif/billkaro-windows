import 'package:billkaro/app/modules/Inventory/controls/inventory_controls_controller.dart';
import 'package:billkaro/app/modules/Inventory/controls/inventory_controls_models.dart';
import 'package:billkaro/app/modules/Inventory/inventory_controller.dart';
import 'package:billkaro/app/services/Modals/inventory/inventory_models.dart';
import 'package:billkaro/config/app_theme.dart';
import 'package:billkaro/config/config.dart';
import 'package:billkaro/utils/staff_access.dart';
import 'package:intl/intl.dart';

const _accent = Color(0xFFEF8819);
const _muted = Color(0xFF6B7280);
const _border = Color(0xFFE5E7EB);
const _good = Color(0xFF16A34A);
const _warn = Color(0xFFD97706);
const _bad = Color(0xFFDC2626);

final _money = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final _date = DateFormat('dd MMM yyyy');
final _dateTime = DateFormat('dd MMM, hh:mm a');

String _qty(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// "Controls" tab of the inventory hub: wastage, stock count, expiry,
/// outlet transfers and reports. Kept identical in both apps; layout adapts
/// to [isWide].
class InventoryControlsTab extends StatefulWidget {
  const InventoryControlsTab({super.key, required this.isWide});
  final bool isWide;

  @override
  State<InventoryControlsTab> createState() => _InventoryControlsTabState();
}

class _InventoryControlsTabState extends State<InventoryControlsTab> {
  final c = Get.put(InventoryControlsController());

  static const _sections = [
    (Icons.delete_sweep_outlined, 'Wastage'),
    (Icons.fact_check_outlined, 'Stock count'),
    (Icons.event_busy_outlined, 'Expiry'),
    (Icons.swap_horiz, 'Transfers'),
    (Icons.insights_outlined, 'Reports'),
  ];

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final light = AppTheme.lightThemeWithPrimary(primary);
    return Theme(
      data: light,
      child: DefaultTextStyle(
        style: light.textTheme.bodyMedium!.copyWith(color: Colors.black87),
        child: ColoredBox(
          color: const Color(0xFFF0F4FA),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Obx(
                    () => Row(
                      children: [
                        for (var i = 0; i < _sections.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              avatar: Icon(
                                _sections[i].$1,
                                size: 18,
                                color: c.section.value == i
                                    ? Colors.white
                                    : _muted,
                              ),
                              label: Text(_sections[i].$2),
                              selected: c.section.value == i,
                              selectedColor: AppColor.primary,
                              labelStyle: TextStyle(
                                color: c.section.value == i
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                              showCheckmark: false,
                              onSelected: (_) => c.openSection(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Obx(() {
                  switch (c.section.value) {
                    case 1:
                      return _StockCountSection(c: c, isWide: widget.isWide);
                    case 2:
                      return _ExpirySection(c: c, isWide: widget.isWide);
                    case 3:
                      return _TransferSection(c: c, isWide: widget.isWide);
                    case 4:
                      return _ReportsSection(c: c, isWide: widget.isWide);
                    default:
                      return _WastageSection(c: c, isWide: widget.isWide);
                  }
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Shared widgets ─────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child, this.title, this.trailing});
  final Widget child;
  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        Icon(icon, size: 40, color: Colors.grey.shade400),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted),
        ),
      ],
    ),
  );
}

Widget _page(bool isWide, List<Widget> children) => ListView(
  padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 12, vertical: 16),
  children: [
    Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  ],
);

/// Two widgets side by side on wide screens, stacked otherwise.
Widget _split(bool isWide, Widget a, Widget b) => isWide
    ? Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: a),
          const SizedBox(width: 16),
          Expanded(flex: 6, child: b),
        ],
      )
    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, b]);

class _MaterialPicker extends StatelessWidget {
  const _MaterialPicker({
    required this.value,
    required this.onChanged,
    this.label = 'Raw material',
  });
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final inv = Get.find<InventoryController>();
    return Obx(() {
      final items = inv.rawMaterials.where((m) => m.isActive).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return DropdownButtonFormField<String>(
        initialValue: items.any((m) => m.id == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final m in items)
            DropdownMenuItem(
              value: m.id,
              child: Text(
                '${m.name}  ·  ${_qty(m.currentStock)} ${m.unit}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      );
    });
  }
}

RawMaterialData? _material(String? id) => id == null
    ? null
    : Get.find<InventoryController>().rawMaterials.firstWhereOrNull(
        (m) => m.id == id,
      );

Widget _primaryButton(String label, IconData icon, VoidCallback? onPressed) =>
    SizedBox(
      height: 44,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );

// ─── Wastage ────────────────────────────────────────────────────

class _WastageSection extends StatefulWidget {
  const _WastageSection({required this.c, required this.isWide});
  final InventoryControlsController c;
  final bool isWide;

  @override
  State<_WastageSection> createState() => _WastageSectionState();
}

class _WastageSectionState extends State<_WastageSection> {
  String? _materialId;
  String _reason = StockReason.spoiled.code;
  final _qtyCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final m = _material(_materialId);
    final qty = _parse(_qtyCtrl.text);
    if (m == null) return showError(description: 'Select a raw material');
    if (qty == null || qty <= 0)
      return showError(description: 'Enter a quantity greater than 0');
    if (qty > m.currentStock + 1e-9) {
      return showError(
        description: 'Only ${_qty(m.currentStock)} ${m.unit} in stock',
      );
    }
    setState(() => _saving = true);
    final ok = await widget.c.recordWastage(
      rawMaterialId: m.id,
      quantity: qty,
      reason: _reason,
      notes: _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    _qtyCtrl.clear();
    _notesCtrl.clear();
    showSuccess(
      description: 'Wastage recorded: ${_qty(qty)} ${m.unit} ${m.name}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _material(_materialId);
    final canEdit = StaffAccess.canAdjustStock;
    final form = _Card(
      title: 'Log wastage',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MaterialPicker(
            value: _materialId,
            onChanged: (v) => setState(() => _materialId = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantity${m == null ? '' : ' (${m.unit})'}',
              helperText: m == null || m.purchasePrice <= 0
                  ? null
                  : 'Cost ${_money.format(m.purchasePrice)} per ${m.unit}',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Reason',
            style: TextStyle(fontWeight: FontWeight.w600, color: _muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in StockReason.wastage)
                ChoiceChip(
                  label: Text(r.label),
                  selected: _reason == r.code,
                  selectedColor: _accent.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() => _reason = r.code),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          _primaryButton(
            _saving ? 'Saving…' : 'Record wastage',
            Icons.delete_outline,
            !canEdit || _saving ? null : _submit,
          ),
          if (!canEdit)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'You do not have permission to adjust stock.',
                style: TextStyle(color: _bad),
              ),
            ),
        ],
      ),
    );

    final inv = Get.find<InventoryController>();
    final recent = _Card(
      title: 'Recent wastage',
      child: Obx(() {
        final rows = inv.transactions
            .where((t) => t.type == 'WASTAGE')
            .take(15)
            .toList();
        if (rows.isEmpty)
          return const _Empty(
            Icons.check_circle_outline,
            'No wastage logged recently',
          );
        return Column(
          children: [
            for (final t in rows)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(0xFFFEE2E2),
                  child: Icon(Icons.delete_outline, size: 16, color: _bad),
                ),
                title: Text(
                  '${_material(t.rawMaterialId)?.name ?? 'Material'} · ${_qty(t.quantity)} ${_material(t.rawMaterialId)?.unit ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    StockReason.labelOf(t.reason),
                    if ((t.notes ?? '').isNotEmpty) t.notes!,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  DateTime.tryParse(t.createdAt) == null
                      ? ''
                      : _dateTime.format(DateTime.parse(t.createdAt).toLocal()),
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              ),
          ],
        );
      }),
    );

    return _page(widget.isWide, [_split(widget.isWide, form, recent)]);
  }
}

// ─── Stock count ────────────────────────────────────────────────

class _StockCountSection extends StatefulWidget {
  const _StockCountSection({required this.c, required this.isWide});
  final InventoryControlsController c;
  final bool isWide;

  @override
  State<_StockCountSection> createState() => _StockCountSectionState();
}

class _StockCountSectionState extends State<_StockCountSection> {
  final _ctrls = <String, TextEditingController>{};
  final _notesCtrl = TextEditingController();
  String _search = '';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    _notesCtrl.dispose();
    super.dispose();
  }

  TextEditingController _ctrl(String id) =>
      _ctrls.putIfAbsent(id, TextEditingController.new);

  Map<String, double> get _entered => {
    for (final e in _ctrls.entries)
      if (_parse(e.value.text) != null && _parse(e.value.text)! >= 0)
        e.key: _parse(e.value.text)!,
  };

  Future<void> _post() async {
    final entered = _entered;
    if (entered.isEmpty)
      return showError(
        description: 'Enter counted quantity for at least one item',
      );
    double value = 0;
    var changed = 0;
    for (final e in entered.entries) {
      final m = _material(e.key);
      if (m == null) continue;
      final diff = e.value - m.currentStock;
      if (diff.abs() > 1e-9) changed++;
      value += diff * m.purchasePrice;
    }
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Post stock count?'),
        content: Text(
          '${entered.length} item(s) counted, $changed with variance.\n'
          'Net variance value: ${_money.format(value)}\n\n'
          'System stock will be set to the counted quantities.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Post count'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _saving = true);
    final res = await widget.c.postStockCount(
      entered,
      notes: _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res == null) return;
    for (final c in _ctrls.values) {
      c.clear();
    }
    _notesCtrl.clear();
    showSuccess(
      description:
          '${res.reference} posted · ${res.itemsWithVariance} variance(s)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final inv = Get.find<InventoryController>();
    final canEdit = StaffAccess.canAdjustStock;

    final sheet = _Card(
      title: 'Physical count',
      trailing: Text(
        'Leave blank to skip',
        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search materials',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final items =
                inv.rawMaterials
                    .where(
                      (m) =>
                          m.isActive &&
                          (_search.isEmpty ||
                              m.name.toLowerCase().contains(_search) ||
                              m.category.toLowerCase().contains(_search)),
                    )
                    .toList()
                  ..sort((a, b) {
                    final cat = a.category.compareTo(b.category);
                    return cat != 0
                        ? cat
                        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
                  });
            if (items.isEmpty)
              return const _Empty(
                Icons.inventory_2_outlined,
                'No raw materials',
              );
            return Column(children: [for (final m in items) _countRow(m)]);
          }),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Notes (e.g. closing count, counted by)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          _primaryButton(
            _saving ? 'Posting…' : 'Post count',
            Icons.fact_check,
            !canEdit || _saving ? null : _post,
          ),
        ],
      ),
    );

    final history = _Card(
      title: 'Count history',
      trailing: IconButton(
        icon: const Icon(Icons.refresh, size: 20),
        onPressed: widget.c.loadStockCounts,
      ),
      child: Obx(() {
        if (widget.c.isLoadingCounts.value && widget.c.stockCounts.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (widget.c.stockCounts.isEmpty)
          return const _Empty(Icons.history, 'No stock counts yet');
        return Column(
          children: [for (final s in widget.c.stockCounts) _historyTile(s)],
        );
      }),
    );

    return _page(widget.isWide, [_split(widget.isWide, sheet, history)]);
  }

  Widget _countRow(RawMaterialData m) {
    final ctrl = _ctrl(m.id);
    final counted = _parse(ctrl.text);
    final diff = counted == null ? null : counted - m.currentStock;
    final color = diff == null || diff.abs() < 1e-9
        ? _muted
        : (diff < 0 ? _bad : _good);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'System: ${_qty(m.currentStock)} ${m.unit}',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(
              diff == null ? '' : '${diff > 0 ? '+' : ''}${_qty(diff)}',
              textAlign: TextAlign.right,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 100,
            child: TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: 'Counted',
                suffixText: m.unit,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyTile(StockCountData s) {
    final v = s.totalVarianceValue;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        s.reference,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${s.createdAt == null ? '' : _dateTime.format(s.createdAt!)} · ${s.itemsCounted} counted · ${s.itemsWithVariance} variance',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Text(
        _money.format(v),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: v < 0 ? _bad : (v > 0 ? _good : _muted),
        ),
      ),
      children: [
        if (s.notes.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(s.notes, style: const TextStyle(color: _muted)),
          ),
        for (final l in s.lines.where((l) => l.variance.abs() > 1e-9))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(l.name),
            subtitle: Text(
              'System ${_qty(l.systemQuantity)} → counted ${_qty(l.countedQuantity)} ${l.unit}',
            ),
            trailing: Text(
              '${l.variance > 0 ? '+' : ''}${_qty(l.variance)} · ${_money.format(l.varianceValue)}',
              style: TextStyle(
                color: l.variance < 0 ? _bad : _good,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Expiry ─────────────────────────────────────────────────────

class _ExpirySection extends StatelessWidget {
  const _ExpirySection({required this.c, required this.isWide});
  final InventoryControlsController c;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return _page(isWide, [
      _Card(
        title: 'Expiring & expired stock',
        trailing: StaffAccess.canAdjustStock
            ? TextButton.icon(
                onPressed: () => showReceiveBatchDialog(c),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Receive with expiry'),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Obx(
              () => Wrap(
                spacing: 6,
                children: [
                  for (final d in const [3, 7, 15, 30])
                    ChoiceChip(
                      label: Text('Next $d days'),
                      selected: c.expiringDays.value == d,
                      onSelected: (_) => c.loadExpiring(d),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Obx(() {
              if (c.isLoadingExpiring.value && c.expiring.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (c.expiring.isEmpty) {
                return const _Empty(
                  Icons.verified_outlined,
                  'Nothing expiring in this window.\nRecord expiry dates when receiving stock to track them here.',
                );
              }
              final value = c.expiring.fold<double>(0, (s, b) => s + b.value);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${c.expiring.length} batch(es) · ${_money.format(value)} at risk',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _warn,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final b in c.expiring) _batchTile(b),
                ],
              );
            }),
          ],
        ),
      ),
    ]);
  }

  Widget _batchTile(BatchData b) {
    final days = b.daysToExpiry ?? 0;
    final color = b.isExpired ? _bad : (days <= 2 ? _warn : _muted);
    final status = b.isExpired
        ? 'Expired ${-days} day(s) ago'
        : days == 0
        ? 'Expires today'
        : 'Expires in $days day(s)';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        color: color.withValues(alpha: 0.05),
      ),
      child: Row(
        children: [
          Icon(
            b.isExpired ? Icons.error_outline : Icons.schedule,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b.rawMaterialName} · ${_qty(b.remainingQuantity)} ${b.unit}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  [
                    status,
                    if (b.expiryDate != null) _date.format(b.expiryDate!),
                    if (b.batchNumber.isNotEmpty) 'Batch ${b.batchNumber}',
                    _money.format(b.value),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ),
          if (StaffAccess.canAdjustStock)
            TextButton(
              onPressed: () async {
                final ok = await Get.dialog<bool>(
                  AlertDialog(
                    title: const Text('Write off batch?'),
                    content: Text(
                      'Record ${_qty(b.remainingQuantity)} ${b.unit} of ${b.rawMaterialName} as wastage (Expired)?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Get.back(result: false),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: () => Get.back(result: true),
                        child: const Text('Write off'),
                      ),
                    ],
                  ),
                );
                if (ok == true && await c.writeOffBatch(b)) {
                  showSuccess(description: 'Batch written off');
                }
              },
              child: const Text('Write off', style: TextStyle(color: _bad)),
            ),
        ],
      ),
    );
  }
}

Future<void> showReceiveBatchDialog(
  InventoryControlsController c, {
  String? rawMaterialId,
}) async {
  String? materialId = rawMaterialId;
  DateTime? expiry;
  final qtyCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final batchCtrl = TextEditingController();
  var saving = false;

  await Get.dialog(
    StatefulBuilder(
      builder: (context, setState) {
        final m = _material(materialId);
        return AlertDialog(
          title: const Text('Receive stock with expiry'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MaterialPicker(
                    value: materialId,
                    onChanged: (v) => setState(() {
                      materialId = v;
                      final mm = _material(v);
                      if (mm != null &&
                          priceCtrl.text.isEmpty &&
                          mm.purchasePrice > 0) {
                        priceCtrl.text = _qty(mm.purchasePrice);
                      }
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'Quantity received${m == null ? '' : ' (${m.unit})'}',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'Unit cost${m == null ? '' : ' per ${m.unit}'}',
                      prefixText: '₹ ',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: batchCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Batch / lot no. (optional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    icon: const Icon(Icons.event),
                    label: Text(
                      expiry == null
                          ? 'Select expiry date'
                          : 'Expiry: ${_date.format(expiry!)}',
                    ),
                    onPressed: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: expiry ?? now.add(const Duration(days: 7)),
                        firstDate: now.subtract(const Duration(days: 365)),
                        lastDate: now.add(const Duration(days: 365 * 5)),
                      );
                      if (picked != null) setState(() => expiry = picked);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final qty = _parse(qtyCtrl.text);
                      if (materialId == null)
                        return showError(description: 'Select a raw material');
                      if (qty == null || qty <= 0)
                        return showError(
                          description: 'Enter a quantity greater than 0',
                        );
                      if (expiry == null && batchCtrl.text.trim().isEmpty) {
                        return showError(
                          description: 'Enter an expiry date or batch number',
                        );
                      }
                      setState(() => saving = true);
                      final ok = await c.receiveBatch(
                        rawMaterialId: materialId!,
                        quantity: qty,
                        unitPrice: _parse(priceCtrl.text),
                        batchNumber: batchCtrl.text.trim(),
                        expiryDate: expiry,
                      );
                      setState(() => saving = false);
                      if (!ok) return;
                      Get.back();
                      showSuccess(description: 'Stock received');
                    },
              child: const Text('Receive'),
            ),
          ],
        );
      },
    ),
  );
  qtyCtrl.dispose();
  priceCtrl.dispose();
  batchCtrl.dispose();
}

// ─── Transfers ──────────────────────────────────────────────────

class _TransferLine {
  String? materialId;
  final qty = TextEditingController();
}

class _TransferSection extends StatefulWidget {
  const _TransferSection({required this.c, required this.isWide});
  final InventoryControlsController c;
  final bool isWide;

  @override
  State<_TransferSection> createState() => _TransferSectionState();
}

class _TransferSectionState extends State<_TransferSection> {
  String? _toOutletId;
  final _lines = <_TransferLine>[_TransferLine()];
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final l in _lines) {
      l.qty.dispose();
    }
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_toOutletId == null)
      return showError(description: 'Select the destination outlet');
    final items = <String, double>{};
    for (final l in _lines) {
      final m = _material(l.materialId);
      final q = _parse(l.qty.text);
      if (m == null && (q ?? 0) <= 0) continue;
      if (m == null)
        return showError(description: 'Select a material for every line');
      if (q == null || q <= 0)
        return showError(description: 'Enter quantity for ${m.name}');
      if (items.containsKey(m.id))
        return showError(description: '${m.name} is listed twice');
      if (q > m.currentStock + 1e-9) {
        return showError(
          description:
              'Only ${_qty(m.currentStock)} ${m.unit} of ${m.name} in stock',
        );
      }
      items[m.id] = q;
    }
    if (items.isEmpty)
      return showError(description: 'Add at least one material');
    setState(() => _saving = true);
    final ref = await widget.c.transferStock(
      toOutletId: _toOutletId!,
      items: items,
      notes: _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ref == null) return;
    setState(() {
      for (final l in _lines) {
        l.qty.dispose();
      }
      _lines
        ..clear()
        ..add(_TransferLine());
      _notesCtrl.clear();
    });
    showSuccess(description: 'Transfer $ref completed');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final inv = Get.find<InventoryController>();
    final form = Obx(() {
      if (c.isLoadingOutlets.value && c.transferOutlets.isEmpty) {
        return const _Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      }
      if (c.transferOutlets.isEmpty) {
        return _Card(
          title: 'Transfer stock',
          child: Column(
            children: [
              const _Empty(
                Icons.store_mall_directory_outlined,
                'Add another outlet to your business to transfer stock between outlets.',
              ),
              TextButton(
                onPressed: c.loadTransferOutlets,
                child: const Text('Refresh'),
              ),
            ],
          ),
        );
      }
      return _Card(
        title: 'Transfer stock to another outlet',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _toOutletId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Destination outlet',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final o in c.transferOutlets)
                  DropdownMenuItem(
                    value: o.id,
                    child: Text(o.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _toOutletId = v),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _lines.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _MaterialPicker(
                        label: 'Material ${i + 1}',
                        value: _lines[i].materialId,
                        onChanged: (v) =>
                            setState(() => _lines[i].materialId = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _lines[i].qty,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Qty',
                          suffixText: _material(_lines[i].materialId)?.unit,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _lines.length == 1
                          ? null
                          : () => setState(
                              () => _lines.removeAt(i).qty.dispose(),
                            ),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _lines.add(_TransferLine())),
                icon: const Icon(Icons.add),
                label: const Text('Add material'),
              ),
            ),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Stock is deducted here and added at the destination immediately. Materials missing there are created automatically.',
              style: TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 12),
            _primaryButton(
              _saving ? 'Transferring…' : 'Transfer stock',
              Icons.swap_horiz,
              !StaffAccess.canAdjustStock || _saving ? null : _submit,
            ),
          ],
        ),
      );
    });

    final recent = _Card(
      title: 'Recent transfers',
      child: Obx(() {
        final rows = inv.transactions
            .where((t) => t.type == 'TRANSFER_IN' || t.type == 'TRANSFER_OUT')
            .take(20)
            .toList();
        if (rows.isEmpty)
          return const _Empty(Icons.swap_horiz, 'No transfers yet');
        return Column(
          children: [
            for (final t in rows)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  t.type == 'TRANSFER_IN'
                      ? Icons.call_received
                      : Icons.call_made,
                  color: t.type == 'TRANSFER_IN' ? _good : _warn,
                ),
                title: Text(
                  '${_material(t.rawMaterialId)?.name ?? 'Material'} · ${_qty(t.quantity)} ${_material(t.rawMaterialId)?.unit ?? ''}',
                ),
                subtitle: Text(
                  [
                    t.reference ?? '',
                    t.notes ?? '',
                  ].where((s) => s.isNotEmpty).join(' · '),
                ),
              ),
          ],
        );
      }),
    );

    return _page(widget.isWide, [_split(widget.isWide, form, recent)]);
  }
}

// ─── Reports ────────────────────────────────────────────────────

class _ReportsSection extends StatelessWidget {
  const _ReportsSection({required this.c, required this.isWide});
  final InventoryControlsController c;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final r = c.report.value;
      final header = Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text(
                '${_date.format(c.reportFrom.value)} – ${_date.format(c.reportTo.value)}',
              ),
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year - 2),
                  lastDate: now,
                  initialDateRange: DateTimeRange(
                    start: c.reportFrom.value,
                    end: c.reportTo.value,
                  ),
                );
                if (picked != null)
                  await c.setReportRange(picked.start, picked.end);
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton(icon: const Icon(Icons.refresh), onPressed: c.loadReport),
        ],
      );

      if (r == null) {
        return _page(isWide, [
          header,
          const SizedBox(height: 12),
          c.isLoadingReport.value
              ? const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              : const _Empty(Icons.insights_outlined, 'No report data'),
        ]);
      }

      final kpis = [
        ('Consumption (sales)', r.sum('consumptionValue'), _muted, null),
        (
          'Wastage',
          r.sum('wastageValue'),
          _bad,
          '${r.sum('wastagePercent').toStringAsFixed(1)}% of usage',
        ),
        (
          'Count variance',
          r.sum('netVarianceValue'),
          r.sum('netVarianceValue') < 0 ? _bad : _good,
          'Short ${_money.format(r.sum('countShortageValue'))} · Excess ${_money.format(r.sum('countExcessValue'))}',
        ),
        ('Purchases', r.sum('purchaseValue'), _muted, null),
        (
          'Transfers in / out',
          r.sum('transferInValue') - r.sum('transferOutValue'),
          _muted,
          'In ${_money.format(r.sum('transferInValue'))} · Out ${_money.format(r.sum('transferOutValue'))}',
        ),
        (
          'Closing stock value',
          r.sum('closingStockValue'),
          AppColor.primary,
          null,
        ),
      ];

      return _page(isWide, [
        header,
        if (c.isLoadingReport.value)
          const LinearProgressIndicator(minHeight: 2),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final cols = box.maxWidth > 900 ? 3 : 2;
            final w = (box.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final k in kpis)
                  Container(
                    width: w,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          k.$1,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _money.format(k.$2),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: k.$3,
                          ),
                        ),
                        if (k.$4 != null)
                          Text(
                            k.$4!,
                            style: const TextStyle(fontSize: 11, color: _muted),
                            maxLines: 2,
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _split(
          isWide,
          _wastageByReason(r),
          _materialTable('Top wastage', r.topWastage, _bad),
        ),
        _menuCosting(r),
        _split(
          isWide,
          _materialTable('Top consumption', r.topConsumption, AppColor.primary),
          _manualAdjustments(r),
        ),
      ]);
    });
  }

  Widget _wastageByReason(InventoryReportData r) {
    final rows = r.wastageByReason;
    final max = rows.fold<double>(0, (m, x) => x.value > m ? x.value : m);
    return _Card(
      title: 'Wastage by reason',
      child: rows.isEmpty
          ? const _Empty(
              Icons.check_circle_outline,
              'No wastage in this period',
            )
          : Column(
              children: [
                for (final x in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${StockReason.labelOf(x.reason)} (${x.count})',
                              ),
                            ),
                            Text(
                              _money.format(x.value),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: max <= 0 ? 0 : x.value / max,
                            minHeight: 8,
                            backgroundColor: _bad.withValues(alpha: 0.12),
                            color: _bad,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _materialTable(
    String title,
    List<ReportMaterialRow> rows,
    Color color,
  ) => _Card(
    title: title,
    child: rows.isEmpty
        ? const _Empty(Icons.inbox_outlined, 'No data in this period')
        : Column(
            children: [
              for (final x in rows.take(10))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(x.name, overflow: TextOverflow.ellipsis),
                      ),
                      Text(
                        '${_qty(x.quantity)} ${x.unit}',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 80,
                        child: Text(
                          _money.format(x.value),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
  );

  Widget _menuCosting(InventoryReportData r) {
    final rows = r.menuCosting;
    Color pctColor(double? p) =>
        p == null ? _muted : (p <= 30 ? _good : (p <= 40 ? _warn : _bad));
    return _Card(
      title: 'Menu costing (food cost %)',
      trailing: const Tooltip(
        message:
            'Recipe cost at current purchase prices vs sale price.\nTarget: 25–35% for most restaurants.',
        child: Icon(Icons.info_outline, size: 18, color: _muted),
      ),
      child: rows.isEmpty
          ? const _Empty(
              Icons.restaurant_menu,
              'Add recipes to menu items to see food cost',
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 44,
                columnSpacing: 24,
                columns: const [
                  DataColumn(label: Text('Item')),
                  DataColumn(label: Text('Price'), numeric: true),
                  DataColumn(label: Text('Recipe cost'), numeric: true),
                  DataColumn(label: Text('Margin'), numeric: true),
                  DataColumn(label: Text('Food cost'), numeric: true),
                ],
                rows: [
                  for (final x in rows)
                    DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(x.itemName),
                              if (x.missingCost)
                                const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: Tooltip(
                                    message:
                                        'Some ingredients have no purchase price',
                                    child: Icon(
                                      Icons.warning_amber,
                                      size: 16,
                                      color: _warn,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DataCell(Text(_money.format(x.salePrice))),
                        DataCell(Text(_money.format(x.recipeCost))),
                        DataCell(Text(_money.format(x.grossMargin))),
                        DataCell(
                          Text(
                            x.foodCostPercent == null
                                ? '—'
                                : '${x.foodCostPercent!.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: pctColor(x.foodCostPercent),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }

  Widget _manualAdjustments(InventoryReportData r) {
    final rows = r.manualAdjustments;
    return _Card(
      title: 'Manual adjustments (${r.manualAdjustmentCount})',
      trailing: const Tooltip(
        message:
            'Stock changed by hand, outside sales, purchases and stock counts. Review for unauthorised changes.',
        child: Icon(Icons.info_outline, size: 18, color: _muted),
      ),
      child: rows.isEmpty
          ? const _Empty(Icons.verified_user_outlined, 'No manual adjustments')
          : Column(
              children: [
                for (final x in rows.take(20))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      x.isIn
                          ? Icons.add_circle_outline
                          : Icons.remove_circle_outline,
                      color: x.isIn ? _good : _bad,
                    ),
                    title: Text(
                      '${x.name} · ${x.isIn ? '+' : '−'}${_qty(x.quantity)} ${x.unit}',
                    ),
                    subtitle: Text(
                      [
                        if (x.createdAt != null) _dateTime.format(x.createdAt!),
                        x.reason == null
                            ? 'No reason given'
                            : StockReason.labelOf(x.reason),
                        if (x.notes.isNotEmpty) x.notes,
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: x.reason == null ? _warn : null),
                    ),
                    trailing: Text(
                      _money.format(x.value),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
    );
  }
}
