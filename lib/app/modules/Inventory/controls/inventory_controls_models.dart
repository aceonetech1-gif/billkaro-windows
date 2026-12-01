// Models for inventory controls: wastage reasons, batches/expiry,
// stock counts, outlet transfers and the inventory report.
// Kept identical in billkaro-app and billkaro_windows.

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? 0;
}

double? _dn(dynamic v) => v == null ? null : _d(v);

int _i(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}') ?? 0;
}

String _s(dynamic v) => v == null ? '' : '$v';

DateTime? _dt(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

List<Map<String, dynamic>> _list(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

/// Reason codes accepted by the backend (`StockMovementReason`).
class StockReason {
  const StockReason(this.code, this.label);
  final String code;
  final String label;

  static const spoiled = StockReason('SPOILED', 'Spoiled');
  static const expired = StockReason('EXPIRED', 'Expired');
  static const burnt = StockReason('BURNT', 'Burnt / overcooked');
  static const spilled = StockReason('SPILLED', 'Spilled / dropped');
  static const overProduction = StockReason('OVER_PRODUCTION', 'Over-production');
  static const customerReturn = StockReason('CUSTOMER_RETURN', 'Customer return');
  static const staffMeal = StockReason('STAFF_MEAL', 'Staff meal');
  static const damaged = StockReason('DAMAGED', 'Damaged');
  static const theft = StockReason('THEFT', 'Theft / missing');
  static const stockCount = StockReason('STOCK_COUNT', 'Stock count');
  static const correction = StockReason('CORRECTION', 'Data correction');
  static const openingStock = StockReason('OPENING_STOCK', 'Opening stock');
  static const transfer = StockReason('TRANSFER', 'Outlet transfer');
  static const other = StockReason('OTHER', 'Other');

  static const wastage = [
    spoiled,
    expired,
    burnt,
    spilled,
    overProduction,
    customerReturn,
    staffMeal,
    damaged,
    other,
  ];

  static const adjustmentIn = [openingStock, correction, other];
  static const adjustmentOut = [correction, damaged, theft, staffMeal, other];

  static const all = [
    spoiled,
    expired,
    burnt,
    spilled,
    overProduction,
    customerReturn,
    staffMeal,
    damaged,
    theft,
    stockCount,
    correction,
    openingStock,
    transfer,
    other,
  ];

  static String labelOf(String? code) {
    if (code == null || code.isEmpty) return '—';
    for (final r in all) {
      if (r.code == code) return r.label;
    }
    return code;
  }
}

class BatchData {
  BatchData({
    required this.id,
    required this.rawMaterialId,
    required this.rawMaterialName,
    required this.unit,
    required this.batchNumber,
    required this.expiryDate,
    required this.initialQuantity,
    required this.remainingQuantity,
    required this.unitPrice,
    required this.daysToExpiry,
    required this.isExpired,
    required this.value,
    required this.createdAt,
  });

  final String id;
  final String rawMaterialId;
  final String rawMaterialName;
  final String unit;
  final String batchNumber;
  final DateTime? expiryDate;
  final double initialQuantity;
  final double remainingQuantity;
  final double unitPrice;
  final int? daysToExpiry;
  final bool isExpired;
  final double value;
  final DateTime? createdAt;

  factory BatchData.fromJson(Map<String, dynamic> j) => BatchData(
    id: _s(j['id']),
    rawMaterialId: _s(j['rawMaterialId']),
    rawMaterialName: _s(j['rawMaterialName']),
    unit: _s(j['unit']),
    batchNumber: _s(j['batchNumber']),
    expiryDate: j['expiryDate'] == null
        ? null
        : DateTime.tryParse('${j['expiryDate']}'),
    initialQuantity: _d(j['initialQuantity']),
    remainingQuantity: _d(j['remainingQuantity']),
    unitPrice: _d(j['unitPrice']),
    daysToExpiry: j['daysToExpiry'] == null ? null : _i(j['daysToExpiry']),
    isExpired: j['isExpired'] == true,
    value: _d(j['value']),
    createdAt: _dt(j['createdAt']),
  );
}

class StockCountLineData {
  StockCountLineData(this.json);
  final Map<String, dynamic> json;
  String get name => _s(json['name']);
  String get unit => _s(json['unit']);
  double get systemQuantity => _d(json['systemQuantity']);
  double get countedQuantity => _d(json['countedQuantity']);
  double get variance => _d(json['variance']);
  double get varianceValue => _d(json['varianceValue']);
}

class StockCountData {
  StockCountData({
    required this.id,
    required this.reference,
    required this.notes,
    required this.itemsCounted,
    required this.itemsWithVariance,
    required this.totalVarianceValue,
    required this.lines,
    required this.createdAt,
  });

  final String id;
  final String reference;
  final String notes;
  final int itemsCounted;
  final int itemsWithVariance;
  final double totalVarianceValue;
  final List<StockCountLineData> lines;
  final DateTime? createdAt;

  factory StockCountData.fromJson(Map<String, dynamic> j) => StockCountData(
    id: _s(j['id']),
    reference: _s(j['reference']),
    notes: _s(j['notes']),
    itemsCounted: _i(j['itemsCounted']),
    itemsWithVariance: _i(j['itemsWithVariance']),
    totalVarianceValue: _d(j['totalVarianceValue']),
    lines: _list(j['lines']).map(StockCountLineData.new).toList(),
    createdAt: _dt(j['createdAt']),
  );
}

class TransferOutletData {
  TransferOutletData(this.id, this.name, this.address);
  final String id;
  final String name;
  final String address;

  factory TransferOutletData.fromJson(Map<String, dynamic> j) =>
      TransferOutletData(
        _s(j['id']),
        _s(j['businessName']).isEmpty ? 'Outlet' : _s(j['businessName']),
        _s(j['outletAddress']),
      );
}

class ReportMaterialRow {
  ReportMaterialRow(this.json);
  final Map<String, dynamic> json;
  String get name => _s(json['name']);
  String get unit => _s(json['unit']);
  double get quantity => _d(json['quantity']);
  double get value => _d(json['value']);
}

class ReportReasonRow {
  ReportReasonRow(this.json);
  final Map<String, dynamic> json;
  String get reason => _s(json['reason']);
  int get count => _i(json['count']);
  double get value => _d(json['value']);
}

class ReportAdjustmentRow {
  ReportAdjustmentRow(this.json);
  final Map<String, dynamic> json;
  DateTime? get createdAt => _dt(json['createdAt']);
  String get name => _s(json['name']);
  String get unit => _s(json['unit']);
  bool get isIn => json['direction'] == 'IN';
  double get quantity => _d(json['quantity']);
  double get value => _d(json['value']);
  String? get reason => json['reason'] as String?;
  String get notes => _s(json['notes']);
}

class MenuCostingRow {
  MenuCostingRow(this.json);
  final Map<String, dynamic> json;
  String get itemName => _s(json['itemName']);
  String get category => _s(json['category']);
  double get salePrice => _d(json['salePrice']);
  double get recipeCost => _d(json['recipeCost']);
  double get grossMargin => _d(json['grossMargin']);
  double? get foodCostPercent => _dn(json['foodCostPercent']);
  bool get missingCost => json['missingCost'] == true;
}

class InventoryReportData {
  InventoryReportData(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get _summary =>
      Map<String, dynamic>.from(json['summary'] as Map? ?? const {});
  double sum(String key) => _d(_summary[key]);
  int get manualAdjustmentCount => _i(_summary['manualAdjustmentCount']);

  List<ReportMaterialRow> get topConsumption =>
      _list(json['topConsumption']).map(ReportMaterialRow.new).toList();
  List<ReportMaterialRow> get topWastage =>
      _list(json['topWastage']).map(ReportMaterialRow.new).toList();
  List<ReportReasonRow> get wastageByReason =>
      _list(json['wastageByReason']).map(ReportReasonRow.new).toList();
  List<ReportAdjustmentRow> get manualAdjustments =>
      _list(json['manualAdjustments']).map(ReportAdjustmentRow.new).toList();
  List<MenuCostingRow> get menuCosting =>
      _list(json['menuCosting']).map(MenuCostingRow.new).toList();
}
