// Card machines (Pine Labs / Paytm EDC / PhonePe POS / other) via
// billkaro-backend `outlets/:outletId/payment-terminals`.
//
// Shared file: identical copy lives in billkaro-app and billkaro_windows.
import 'package:billkaro/config/config.dart' hide Response;
import 'package:dio/dio.dart';

class TerminalField {
  TerminalField({
    required this.key,
    required this.label,
    required this.secret,
    required this.required,
    this.hint,
  });

  factory TerminalField.fromJson(Map<String, dynamic> j) => TerminalField(
    key: '${j['key']}',
    label: '${j['label']}',
    secret: j['secret'] == true,
    required: j['required'] == true,
    hint: j['hint']?.toString(),
  );

  final String key;
  final String label;
  final bool secret;
  final bool required;
  final String? hint;
}

class TerminalProviderInfo {
  TerminalProviderInfo({required this.id, required this.name, required this.fields});

  factory TerminalProviderInfo.fromJson(Map<String, dynamic> j) =>
      TerminalProviderInfo(
        id: '${j['id']}',
        name: '${j['name']}',
        fields: ((j['fields'] as List?) ?? [])
            .map((e) => TerminalField.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  final String id;
  final String name;
  final List<TerminalField> fields;
}

class PaymentTerminal {
  PaymentTerminal({
    required this.id,
    required this.provider,
    required this.name,
    required this.environment,
    required this.config,
    required this.secretsSet,
    required this.isActive,
    required this.isDefault,
  });

  factory PaymentTerminal.fromJson(Map<String, dynamic> j) => PaymentTerminal(
    id: '${j['id']}',
    provider: '${j['provider']}',
    name: '${j['name']}',
    environment: '${j['environment'] ?? 'mock'}',
    config: Map<String, String>.from(
      (j['config'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {},
    ),
    secretsSet: ((j['secretsSet'] as List?) ?? []).map((e) => '$e').toList(),
    isActive: j['isActive'] != false,
    isDefault: j['isDefault'] == true,
  );

  final String id;
  final String provider;
  final String name;
  final String environment;
  final Map<String, String> config;
  final List<String> secretsSet;
  final bool isActive;
  final bool isDefault;

  String get providerLabel => switch (provider) {
    'pinelabs' => 'Pine Labs',
    'paytm' => 'Paytm EDC',
    'phonepe' => 'PhonePe POS',
    _ => config['machineName']?.isNotEmpty == true
        ? config['machineName']!
        : 'Other machine',
  };
}

class TerminalPayment {
  TerminalPayment({
    required this.id,
    required this.status,
    required this.amount,
    this.approvalCode,
    this.rrn,
    this.cardLast4,
    this.paymentMode,
    this.message,
    this.txnNumber,
    this.provider,
  });

  factory TerminalPayment.fromJson(Map<String, dynamic> j) => TerminalPayment(
    id: '${j['id']}',
    status: '${j['status']}',
    amount: (j['amount'] is num)
        ? (j['amount'] as num).toDouble()
        : double.tryParse('${j['amount']}') ?? 0,
    approvalCode: j['approvalCode']?.toString(),
    rrn: j['rrn']?.toString(),
    cardLast4: j['cardLast4']?.toString(),
    paymentMode: j['paymentMode']?.toString(),
    message: j['message']?.toString(),
    txnNumber: j['txnNumber']?.toString(),
    provider: j['provider']?.toString(),
  );

  final String id;
  final String status; // pending | success | failed | cancelled
  final double amount;
  final String? approvalCode;
  final String? rrn;
  final String? cardLast4;
  final String? paymentMode;
  final String? message;
  final String? txnNumber;
  final String? provider;

  bool get isPending => status == 'pending';
  bool get isSuccess => status == 'success';

  /// BillKaro payment method for the bill: 'upi' or 'card'.
  String get billPaymentMethod => paymentMode == 'upi' ? 'upi' : 'card';

  Map<String, dynamic> toOrderJson() => {
    'id': id,
    'provider': provider,
    'txnNumber': txnNumber,
    'approvalCode': approvalCode,
    'rrn': rrn,
    'cardLast4': cardLast4,
    'paymentMode': paymentMode,
    'amount': amount,
  };
}

class PaymentTerminalException implements Exception {
  PaymentTerminalException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PaymentTerminalService {
  PaymentTerminalService._();
  static final PaymentTerminalService instance = PaymentTerminalService._();

  Dio get _dio => Get.find<Dio>();

  String get _outletId {
    final id = Get.find<AppPref>().selectedOutlet?.id;
    if (id == null || id.isEmpty) {
      throw PaymentTerminalException('No outlet selected');
    }
    return id;
  }

  String get _base => 'outlets/$_outletId/payment-terminals';
  String get _payBase => 'outlets/$_outletId/terminal-payments';

  /// Cached list so the billing screen can decide whether to show the button.
  final RxList<PaymentTerminal> terminals = <PaymentTerminal>[].obs;
  List<TerminalProviderInfo>? _providers;

  Future<dynamic> _call(Future<Response<dynamic>> Function() req) async {
    try {
      final res = await req();
      final code = res.statusCode ?? 0;
      final body = res.data;
      if (code >= 400) {
        throw PaymentTerminalException(_messageFrom(body) ?? 'Request failed ($code)');
      }
      return body is Map ? body['data'] : body;
    } on DioException catch (e) {
      throw PaymentTerminalException(
        _messageFrom(e.response?.data) ?? e.message ?? 'Network error',
      );
    }
  }

  String? _messageFrom(dynamic body) {
    if (body is Map) {
      final m = body['message'];
      if (m is List) return m.join(', ');
      if (m != null) return '$m';
    }
    return null;
  }

  Future<List<TerminalProviderInfo>> providers() async {
    if (_providers != null) return _providers!;
    final data = await _call(() => _dio.get('$_base/providers'));
    _providers = ((data as List?) ?? [])
        .map((e) => TerminalProviderInfo.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return _providers!;
  }

  Future<List<PaymentTerminal>> loadTerminals() async {
    final data = await _call(() => _dio.get(_base));
    final list = ((data as List?) ?? [])
        .map((e) => PaymentTerminal.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    terminals.assignAll(list);
    return list;
  }

  /// Best-effort refresh for the billing screen (never throws).
  Future<void> refreshQuietly() async {
    try {
      await loadTerminals();
    } catch (_) {}
  }

  List<PaymentTerminal> get activeTerminals =>
      terminals.where((t) => t.isActive).toList();

  Future<PaymentTerminal> create(Map<String, dynamic> body) async {
    final data = await _call(() => _dio.post(_base, data: body));
    await refreshQuietly();
    return PaymentTerminal.fromJson(Map<String, dynamic>.from(data));
  }

  Future<PaymentTerminal> update(String id, Map<String, dynamic> body) async {
    final data = await _call(() => _dio.patch('$_base/$id', data: body));
    await refreshQuietly();
    return PaymentTerminal.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> remove(String id) async {
    await _call(() => _dio.delete('$_base/$id'));
    await refreshQuietly();
  }

  Future<String> check(String id) async {
    final data = await _call(() => _dio.post('$_base/$id/check'));
    return '${(data as Map?)?['message'] ?? ''}';
  }

  Future<TerminalPayment> charge(
    String terminalId, {
    required double amount,
    String? orderRef,
    String paymentMode = 'any',
  }) async {
    final data = await _call(
      () => _dio.post(
        '$_base/$terminalId/charge',
        data: {
          'amount': double.parse(amount.toStringAsFixed(2)),
          if (orderRef != null) 'orderRef': orderRef,
          'paymentMode': paymentMode,
        },
      ),
    );
    return TerminalPayment.fromJson(Map<String, dynamic>.from(data));
  }

  Future<TerminalPayment> status(String paymentId) async {
    final data = await _call(() => _dio.get('$_payBase/$paymentId'));
    return TerminalPayment.fromJson(Map<String, dynamic>.from(data));
  }

  Future<TerminalPayment> cancel(String paymentId) async {
    final data = await _call(() => _dio.post('$_payBase/$paymentId/cancel'));
    return TerminalPayment.fromJson(Map<String, dynamic>.from(data));
  }

  Future<TerminalPayment> confirmManual(
    String paymentId, {
    required String approvalCode,
    String paymentMode = 'card',
    String? cardLast4,
  }) async {
    final data = await _call(
      () => _dio.post(
        '$_payBase/$paymentId/confirm-manual',
        data: {
          'approvalCode': approvalCode,
          'paymentMode': paymentMode,
          if (cardLast4 != null && cardLast4.isNotEmpty) 'cardLast4': cardLast4,
        },
      ),
    );
    return TerminalPayment.fromJson(Map<String, dynamic>.from(data));
  }
}
