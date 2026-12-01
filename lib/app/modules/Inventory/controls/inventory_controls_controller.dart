import 'dart:async';

import 'package:billkaro/app/modules/Inventory/controls/inventory_controls_models.dart';
import 'package:billkaro/app/modules/Inventory/inventory_controller.dart';
import 'package:billkaro/config/config.dart';
import 'package:billkaro/utils/staff_access.dart';
import 'package:dio/dio.dart';

/// Wastage, expiry/batches, physical stock counts, outlet transfers and
/// inventory reports. Talks to `outlets/:id/inventory/*` via the shared Dio.
/// Kept identical in billkaro-app and billkaro_windows.
class InventoryControlsController extends BaseController {
  final section = 0.obs;

  final expiringDays = 7.obs;
  final expiring = <BatchData>[].obs;
  final isLoadingExpiring = false.obs;

  final stockCounts = <StockCountData>[].obs;
  final isLoadingCounts = false.obs;

  final transferOutlets = <TransferOutletData>[].obs;
  final isLoadingOutlets = false.obs;

  final report = Rxn<InventoryReportData>();
  final isLoadingReport = false.obs;
  final reportFrom = DateTime.now().subtract(const Duration(days: 29)).obs;
  final reportTo = DateTime.now().obs;

  Dio get _dio => Get.find<Dio>();
  InventoryController get inventory => Get.find<InventoryController>();
  String get outletId => appPref.selectedOutlet?.id ?? '';
  String get userId => appPref.user?.id ?? '';
  String get _base => 'outlets/$outletId/inventory';

  @override
  void onInit() {
    super.onInit();
    loadExpiring();
  }

  /// Loads data for the section the user just opened.
  void openSection(int index) {
    section.value = index;
    switch (index) {
      case 1:
        if (stockCounts.isEmpty) loadStockCounts();
      case 2:
        loadExpiring();
      case 3:
        if (transferOutlets.isEmpty) loadTransferOutlets();
      case 4:
        if (report.value == null) loadReport();
    }
  }

  dynamic _data(dynamic res) => res is Map ? res['data'] : null;

  Future<dynamic> _get(String path, [Map<String, dynamic>? query]) =>
      callApi(
        _dio.get(path, queryParameters: query).then((r) => r.data),
        showLoader: false,
      );

  Future<dynamic> _post(String path, Map<String, dynamic> body) => callApi(
    _dio.post(path, data: body).then((r) => r.data),
  );

  void _refreshInventory() {
    unawaited(
      Future.wait([
        inventory.loadRawMaterials(),
        inventory.loadTransactions(),
        inventory.loadDashboard(),
      ]),
    );
  }

  // ─── Wastage ────────────────────────────────────────────────

  Future<bool> recordWastage({
    required String rawMaterialId,
    required double quantity,
    required String reason,
    String? notes,
  }) async {
    if (!StaffAccess.ensure(StaffAccess.canAdjustStock)) return false;
    final res = await _post('$_base/stock-transactions', {
      'userId': userId,
      'outletId': outletId,
      'rawMaterialId': rawMaterialId,
      'type': 'WASTAGE',
      'quantity': quantity,
      'reason': reason,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    if (res == null) return false;
    _refreshInventory();
    if (report.value != null) unawaited(loadReport());
    return true;
  }

  // ─── Batches & expiry ───────────────────────────────────────

  Future<void> loadExpiring([int? days]) async {
    if (outletId.isEmpty) return;
    if (days != null) expiringDays.value = days;
    isLoadingExpiring.value = true;
    final res = await _get('$_base/batches/expiring', {
      'days': expiringDays.value,
    });
    isLoadingExpiring.value = false;
    final data = _data(res);
    if (data is List) {
      expiring.assignAll(
        data.whereType<Map>().map(
          (e) => BatchData.fromJson(Map<String, dynamic>.from(e)),
        ),
      );
    }
  }

  Future<List<BatchData>> loadBatchesFor(String rawMaterialId) async {
    final res = await _get('$_base/batches', {'rawMaterialId': rawMaterialId});
    final data = _data(res);
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => BatchData.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Stock received outside a PO, recorded with a batch / expiry date.
  Future<bool> receiveBatch({
    required String rawMaterialId,
    required double quantity,
    double? unitPrice,
    String? batchNumber,
    DateTime? expiryDate,
    String? notes,
  }) async {
    if (!StaffAccess.ensure(StaffAccess.canAdjustStock)) return false;
    final res = await _post('$_base/stock-transactions', {
      'userId': userId,
      'outletId': outletId,
      'rawMaterialId': rawMaterialId,
      'type': 'PURCHASE',
      'quantity': quantity,
      if (unitPrice != null) 'unitPrice': unitPrice,
      if (batchNumber != null && batchNumber.isNotEmpty)
        'batchNumber': batchNumber,
      if (expiryDate != null) 'expiryDate': _ymd(expiryDate),
      'notes': (notes == null || notes.isEmpty) ? 'Stock received' : notes,
    });
    if (res == null) return false;
    _refreshInventory();
    unawaited(loadExpiring());
    return true;
  }

  Future<bool> writeOffBatch(BatchData batch, {String? reason}) async {
    if (!StaffAccess.ensure(StaffAccess.canAdjustStock)) return false;
    final res = await _post('$_base/batches/${batch.id}/write-off', {
      'userId': userId,
      'reason': reason ?? StockReason.expired.code,
    });
    if (res == null) return false;
    expiring.removeWhere((b) => b.id == batch.id);
    _refreshInventory();
    return true;
  }

  // ─── Stock count ────────────────────────────────────────────

  Future<void> loadStockCounts() async {
    if (outletId.isEmpty) return;
    isLoadingCounts.value = true;
    final res = await _get('$_base/stock-counts');
    isLoadingCounts.value = false;
    final data = _data(res);
    if (data is List) {
      stockCounts.assignAll(
        data.whereType<Map>().map(
          (e) => StockCountData.fromJson(Map<String, dynamic>.from(e)),
        ),
      );
    }
  }

  /// [counted] maps rawMaterialId → physically counted quantity.
  Future<StockCountData?> postStockCount(
    Map<String, double> counted, {
    String? notes,
  }) async {
    if (!StaffAccess.ensure(StaffAccess.canAdjustStock)) return null;
    if (counted.isEmpty) {
      showError(description: 'Enter at least one counted quantity');
      return null;
    }
    final res = await _post('$_base/stock-counts', {
      'userId': userId,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      'lines': [
        for (final e in counted.entries)
          {'rawMaterialId': e.key, 'countedQuantity': e.value},
      ],
    });
    final data = _data(res);
    if (data is! Map) return null;
    final count = StockCountData.fromJson(Map<String, dynamic>.from(data));
    stockCounts.insert(0, count);
    _refreshInventory();
    return count;
  }

  // ─── Transfers ──────────────────────────────────────────────

  Future<void> loadTransferOutlets() async {
    if (outletId.isEmpty) return;
    isLoadingOutlets.value = true;
    final res = await _get('$_base/transfer-outlets');
    isLoadingOutlets.value = false;
    final data = _data(res);
    if (data is List) {
      transferOutlets.assignAll(
        data.whereType<Map>().map(
          (e) => TransferOutletData.fromJson(Map<String, dynamic>.from(e)),
        ),
      );
    }
  }

  /// [items] maps rawMaterialId → quantity (in this outlet's unit).
  Future<String?> transferStock({
    required String toOutletId,
    required Map<String, double> items,
    String? notes,
  }) async {
    if (!StaffAccess.ensure(StaffAccess.canAdjustStock)) return null;
    final res = await _post('$_base/transfers', {
      'userId': userId,
      'toOutletId': toOutletId,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      'items': [
        for (final e in items.entries)
          {'rawMaterialId': e.key, 'quantity': e.value},
      ],
    });
    if (res == null) return null;
    _refreshInventory();
    final data = _data(res);
    return data is Map ? '${data['reference'] ?? ''}' : '';
  }

  // ─── Reports ────────────────────────────────────────────────

  Future<void> loadReport() async {
    if (outletId.isEmpty) return;
    isLoadingReport.value = true;
    final res = await _get('$_base/reports', {
      'from': _ymd(reportFrom.value),
      'to': _ymd(reportTo.value),
    });
    isLoadingReport.value = false;
    final data = _data(res);
    if (data is Map) {
      report.value = InventoryReportData(Map<String, dynamic>.from(data));
    }
  }

  Future<void> setReportRange(DateTime from, DateTime to) async {
    reportFrom.value = from;
    reportTo.value = to;
    await loadReport();
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
