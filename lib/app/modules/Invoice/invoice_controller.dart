import 'dart:io';
import 'dart:ui' as ui;
import 'package:billkaro/app/services/Modals/orders/createOrders/createOrder_request.dart';
import 'package:billkaro/app/utils/pos_cart_line.dart';
import 'package:billkaro/app/services/printerService.dart/thermal_printer/thermal_printer_service.dart';
import 'package:billkaro/config/config.dart';
import 'package:billkaro/utils/bill_tax_rows.dart';
import 'package:billkaro/utils/date_util.dart';
import 'package:billkaro/app/services/download/download_notification_service.dart';
import 'package:billkaro/app/services/download/file_download_service.dart';
import 'package:billkaro/utils/extensions.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class InvoicePreviewController extends BaseController {
  final phone = ''.obs;
  final date = formatDate(DateTime.now().toString()).obs;
  final time = formatTime(DateTime.now().toString()).obs;
  final invoiceNo = ''.obs;
  var orderFrom = ''.obs;
  var customerName = ''.obs;
  var customerPhone = ''.obs;
  var paymentMode = ''.obs;
  var tableNumber = ''.obs;
  pw.Document pdf = pw.Document();

  RxList<OrderItem> itemList = <OrderItem>[].obs;

  final discount = 0.0.obs;
  final serviceCharge = 0.0.obs;

  final upiId = ''.obs;
  final businessName = ''.obs;
  final headerMessage = ''.obs;
  final footerMessage = ''.obs;

  /// Bill settings from App Settings; refreshed via [getUserDetails].
  final showBrandName = true.obs;
  final showAddress = true.obs;
  final showGstin = true.obs;
  final showFssai = true.obs;
  final showPhone = true.obs;
  final showInvoiceNo = true.obs;
  final showOutletName = true.obs;
  final showFooter = true.obs;
  final showLogo = true.obs;
  final showQr = true.obs;
  final logoScale = 1.0.obs;
  pw.ImageProvider? qrCodeImageProvider;

  double get subtotal => itemList.fold(0.0, (sum, item) {
    final price = (item.salePrice ?? 0).toDouble();
    final quantity = item.quantity ?? 1;
    return sum + (price * quantity);
  });

  double get totalTax => itemList.fold(0.0, (sum, item) {
    final price = (item.salePrice ?? 0).toDouble();
    final quantity = item.quantity ?? 1;
    final gstRate = (item.gst ?? 0).toDouble();
    final lineTotal = price * quantity;
    return sum + (lineTotal * gstRate / 100.0);
  });

  double get totalAmount =>
      subtotal + totalTax + serviceCharge.value - discount.value;

  /// "Tax (GST)" or CGST/SGST rows, matching the printed bill.
  List<({String label, double amount})> get taxRows => billTaxRows(
    lines: itemList.map((i) => (amount: i.salePrice * i.quantity, rate: i.gst)),
    totalTax: totalTax,
    split: appPref.splitGstOnBill,
  );

  /// Builds the invoice PDF document matching the preview screen layout.
  void _buildPdfDocument() {
    final user = appPref.user!;
    final outlet = appPref.selectedOutlet!;

    pdf = pw.Document();
    // MultiPage auto-creates extra pages when item rows overflow A4 height.
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        build: (pw.Context context) {
          return [
            // --- Custom Header Message ---
            if (headerMessage.value.isNotEmpty) ...[
              pw.Text(
                headerMessage.value,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
            ],

            // --- Business Header ---
            if (showBrandName.value)
              pw.Text(
                '${user.brandName},',
                style: const pw.TextStyle(fontSize: 14),
              ),
            if (showOutletName.value && businessName.value.isNotEmpty)
              pw.Text(
                businessName.value,
                style: const pw.TextStyle(fontSize: 14),
              ),
            if (showAddress.value)
              pw.Text(
              user.address ?? '',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 12),
            ),
            if (showGstin.value)
              pw.Text(
              'GSTIN No: ${outlet.gstinNumber ?? 'N/A'}',
              style: const pw.TextStyle(fontSize: 12),
            ),
            if (showFssai.value)
              pw.Text(
              'FSSAI No: ${outlet.fssaiNumber ?? 'N/A'}',
              style: const pw.TextStyle(fontSize: 12),
            ),
            if (showPhone.value)
              pw.Text(
              'Phone No: ${outlet.phoneNumber ?? 'N/A'}',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 10),
            _buildDottedLine(),
            pw.SizedBox(height: 10),

            // --- Invoice Title ---
            pw.Text(
              'Invoice',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),
            _buildDottedLine(),
            pw.SizedBox(height: 10),

            // --- Order Source ---
            pw.Text(
              '* ${orderFrom.value} *',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),

            // --- Customer & Date Info ---
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Bill To : ${customerName.value}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                    ),
                    if (customerPhone.value.isNotEmpty)
                      pw.Text(
                        'Phone : ${customerPhone.value}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                      ),
                    pw.Text(
                      'Payment In : ${paymentMode.value}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Date: ${date.value}', style: const pw.TextStyle(fontSize: 12)),
                    pw.Text('Time: ${time.value}', style: const pw.TextStyle(fontSize: 12)),
                    if (showInvoiceNo.value)
                      pw.Text('Invoice no: ${invoiceNo.value}', style: const pw.TextStyle(fontSize: 12)),
                    if (tableNumber.value.isNotEmpty)
                      pw.Text(
                        'Table no: ${tableNumber.value}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                      ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            _buildDottedLine(),
            pw.SizedBox(height: 10),

            // --- Table Header ---
            pw.Row(
              children: [
                pw.Expanded(flex: 3, child: pw.Text('Item Name', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
                pw.Expanded(flex: 1, child: pw.Text('Qty', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
                pw.Expanded(flex: 1, child: pw.Text('Price', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
                pw.Expanded(flex: 1, child: pw.Text('GST', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
                pw.Expanded(flex: 1, child: pw.Text('Amount', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
              ],
            ),
            pw.SizedBox(height: 10),

            // --- Items (flat list so MultiPage can split across pages) ---
            ...itemList.map((item) {
              final quantity = item.quantity ?? 1;
              final price = (item.salePrice ?? 0).toDouble();
              final amount = price * quantity;
              final gstRate = (item.gst ?? 0).toDouble();
              final gstLabel = gstRate <= 0
                  ? '-'
                  : gstRate == gstRate.roundToDouble()
                      ? '${gstRate.toInt()}%'
                      : '${gstRate.toStringAsFixed(1)}%';
              return pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            PosCartLine.invoiceLineName(
                              itemName: item.itemName,
                              variantName: item.variantName,
                            ),
                            style: const pw.TextStyle(fontSize: 12),
                          ),
                          if (item.comboIncludes != null)
                            pw.Text(
                              item.comboIncludes!,
                              style: const pw.TextStyle(fontSize: 10),
                            ),
                        ],
                      ),
                    ),
                    pw.Expanded(flex: 1, child: pw.Text('x$quantity', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 12))),
                    pw.Expanded(flex: 1, child: pw.Text(PosCartLine.invoicePriceLabel(price, itemRemark: item.itemRemark, pdfStyle: true), textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 12))),
                    pw.Expanded(flex: 1, child: pw.Text(gstLabel, textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 12))),
                    pw.Expanded(flex: 1, child: pw.Text(PosCartLine.invoiceAmountLabel(price, quantity, itemRemark: item.itemRemark, pdfStyle: true), textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 12))),
                  ],
                ),
              );
            }),
            pw.SizedBox(height: 10),
            _buildDottedLine(),
            pw.SizedBox(height: 10),

            // --- Subtotal ---
            _buildSummaryRow('Subtotal', 'Rs ${subtotal.toStringAsFixed(2)}'),

            // --- Tax ---
            for (final row in taxRows) ...[
              pw.SizedBox(height: 5),
              _buildSummaryRow(row.label, 'Rs ${row.amount.toStringAsFixed(2)}'),
            ],

            // --- Service Charge ---
            if (serviceCharge.value > 0) ...[
              pw.SizedBox(height: 5),
              _buildSummaryRow('Service Charge', 'Rs ${serviceCharge.value.toStringAsFixed(2)}'),
            ],

            // --- Discount ---
            if (discount.value > 0) ...[
              pw.SizedBox(height: 5),
              _buildSummaryRow('Discount', '- Rs ${discount.value.toStringAsFixed(2)}'),
            ],
            pw.SizedBox(height: 10),

            // --- Total ---
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Total', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text('Rs ${totalAmount.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              ],
            ),
            pw.SizedBox(height: 10),
            _buildDottedLine(),
            pw.SizedBox(height: 10),

            // --- Footer message, or the default terms when there is none;
            // nothing at all when the footer is disabled. ---
            if (!showFooter.value)
              pw.SizedBox()
            else if (footerMessage.value.isNotEmpty)
              pw.Center(
                child: pw.Text(
                  footerMessage.value,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 11),
                ),
              )
            else
              pw.Center(
                child: pw.Column(children: [
                  pw.Text('Terms & Conditions', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                  pw.SizedBox(height: 4),
                  pw.Text('Thank you for doing business with us.', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 11)),
                ]),
              ),

            // --- QR Code ---
            if (showQr.value && upiId.value.isNotEmpty && qrCodeImageProvider != null) ...[
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.Column(children: [
                  pw.Text('Scan to Pay', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 10),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey400),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Image(qrCodeImageProvider!, width: 100, height: 100),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text('UPI ID: ${upiId.value}', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey)),
                  pw.Text('Amount: Rs ${totalAmount.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                ]),
              ),
              pw.SizedBox(height: 10),
              _buildDottedLine(),
            ],
          ];
        },
      ),
    );
  }

  pw.Widget _buildSummaryRow(String label, String value) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 12)),
        pw.Text(value, style: const pw.TextStyle(fontSize: 12)),
      ],
    );
  }

  Future<void> _withLoader(Future<void> Function() fn) async {
    // Track our own route so it is always removed, even if a snackbar/toast
    // or another route is on top (Get.isDialogOpen would be false then).
    final nav = Get.key.currentState;
    Route<void>? route;
    if (nav != null) {
      route = DialogRoute<void>(
        context: nav.context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
      nav.push(route);
    }
    try {
      await fn();
    } finally {
      final r = route;
      if (r != null && r.isActive) r.navigator?.removeRoute(r);
    }
  }

  Future<void> downloadPdf() async {
    const notificationId =
        DownloadNotificationService.invoiceDownloadNotificationId;
    try {
      await DownloadNotificationService.instance.notifyProgress(
        notificationId: notificationId,
        title: 'Invoice downloading',
        body: 'Preparing your invoice PDF…',
      );

      _buildPdfDocument();
      await _savePdf(pdf, notificationId: notificationId);
    } catch (e) {
      await DownloadNotificationService.instance.notifyFailed(
        notificationId: notificationId,
        title: 'Download failed',
        body: 'Failed to download invoice',
      );
      showError(description: 'Failed to download PDF: $e');
    }
  }

  Future<void> sharePdfFromAppBar() async {
    try {
      await _withLoader(() async {
        _buildPdfDocument();
        await sharePdf(pdf);
      });
    } catch (e) {
      showError(description: 'Failed to share PDF: $e');
    }
  }

  void getUserDetails() {
    phone.value = appPref.selectedOutlet!.phoneNumber ?? '';
    upiId.value = appPref.selectedOutlet?.upiId ?? '';
    businessName.value = appPref.selectedOutlet?.businessName ?? '';
    headerMessage.value =
        appPref.showBillHeader ? appPref.billHeaderMessage : '';
    footerMessage.value =
        appPref.showBillFooter ? appPref.billFooterMessage : '';
    showBrandName.value = appPref.showBrandNameOnBill;
    showAddress.value = appPref.showAddressOnBill;
    showGstin.value = appPref.showGstinOnBill;
    showFssai.value = appPref.showFssaiOnBill;
    showPhone.value = appPref.showPhoneOnBill;
    showInvoiceNo.value = appPref.showInvoiceNoOnBill;
    showOutletName.value = appPref.showOutletNameOnBill;
    showFooter.value = appPref.showBillFooter;
    showLogo.value = appPref.showLogoOnBill;
    showQr.value = appPref.showQrOnBill;
    logoScale.value = appPref.billLogoScale;
  }

  void getItemList() {
    final rawArgs = Get.arguments ?? Modular.args.data;
    final map = rawArgs is Map ? rawArgs : null;

    final invoice = map?['invoice'] as CreateorderRequest?;
    if (invoice == null) {
      // Screen opened without required arguments; keep UI alive instead of crashing.
      itemList.clear();
      invoiceNo.value = '';
      discount.value = 0.0;
      serviceCharge.value = 0.0;
      orderFrom.value = '';
      customerName.value = '';
      customerPhone.value = '';
      paymentMode.value = '';
      tableNumber.value = '';
      _generateQRCode();
      return;
    }

    itemList.value = invoice.items ?? [];
    invoiceNo.value = invoice.billNumber ?? '';
    discount.value = invoice.discount ?? 0.0;
    serviceCharge.value = invoice.serviceCharge ?? 0.0;
    orderFrom.value = (map?['orderFrom'] ?? '').toString();
    customerName.value = invoice.customerName ?? '';
    customerPhone.value = invoice.phoneNumber ?? '';
    paymentMode.value = invoice.paymentReceivedIn ?? '';
    // Old/closed orders: show the original order date & time, not "now".
    final createdAt = map?['createdAt']?.toString();
    if (createdAt != null && createdAt.isNotEmpty) {
      final d = formatDate(createdAt);
      final t = formatTime(createdAt);
      if (d.isNotEmpty) date.value = d;
      if (t.isNotEmpty) time.value = t;
    }
    _scheduleAutoWhatsApp(map);
    tableNumber.value = (invoice.tableNumber ?? '').trim();
    _generateQRCode();
  }

  Future<void> _generateQRCode() async {
    if (upiId.value.isEmpty) {
      qrCodeImageProvider = null;
      return;
    }
    try {
      final upiUrl = generateUpiUrl();
      if (upiUrl.isEmpty) {
        qrCodeImageProvider = null;
        return;
      }
      final result = QrValidator.validate(
        data: upiUrl,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.L,
      );
      if (result.status != QrValidationStatus.valid) {
        qrCodeImageProvider = null;
        return;
      }
      final painter = QrPainter.withQr(
        qr: result.qrCode!,
        color: const Color(0xFF000000),
        emptyColor: const Color(0xFFFFFFFF),
        gapless: true,
      );
      final picData = await painter.toImageData(
        300,
        format: ui.ImageByteFormat.png,
      );
      if (picData == null) {
        qrCodeImageProvider = null;
        return;
      }
      qrCodeImageProvider = pw.MemoryImage(picData.buffer.asUint8List());
    } catch (_) {
      qrCodeImageProvider = null;
    }
  }

  String generateUpiUrl() {
    if (upiId.value.isEmpty) return '';
    final amount = totalAmount.toStringAsFixed(2);
    final merchantName = Uri.encodeComponent(
      businessName.value.isNotEmpty ? businessName.value : 'Payment',
    );
    final transactionNote = Uri.encodeComponent('Invoice ${invoiceNo.value}');
    return 'upi://pay?pa=${upiId.value}&pn=$merchantName&am=$amount&cu=INR&tn=$transactionNote';
  }

  Future<void> generateAndPrintInvoice() async {
    // Never leave the Windows overlay loader up across Connect Printer —
    // that overlay paints above Get.dialog and looks like an infinite spinner.
    dismissAllAppLoader();

    try {
      _buildPdfDocument();

      // printInvoice may open Connect Printer; loader must stay off until that resolves.
      await ThermalPrinterService.instance.printInvoice(
        brandName: appPref.user!.brandName ?? '',
        businessName: appPref.selectedOutlet!.businessName ?? '',
        address: appPref.user!.address ?? '',
        city: appPref.user!.city ?? '',
        zipcode: appPref.user!.zipcode ?? '',
        state: appPref.user!.state ?? '',
        orderFrom: orderFrom.value,
        customerName: customerName.value,
        paymentMode: paymentMode.value,
        date: date.value,
        time: time.value,
        fssaiNumber: appPref.selectedOutlet!.fssaiNumber ?? '',
        gstinNumber: appPref.selectedOutlet!.gstinNumber ?? '',
        invoiceNo: invoiceNo.value,
        tableNumber: tableNumber.value,
        items: itemList,
        subtotal: subtotal,
        totalTax: totalTax,
        serviceCharge: serviceCharge.value,
        discount: discount.value,
        totalAmount: totalAmount,
        upiId: appPref.selectedOutlet!.upiId ?? '',
      );

      showSuccess(description: 'Invoice printed successfully');

      // Pop only after success. Route was opened with Modular, not Get.back().
      if (Modular.to.canPop()) {
        Modular.to.pop();
      }
    } catch (e) {
      dismissAllAppLoader();
      debugPrint('Failed to print invoice: $e');
      showError(description: 'Failed to print invoice: $e');
    }
  }

  String _sanitizeFileName(String name) {
    if (name.isEmpty) return 'invoice';
    return name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_').trim();
  }

  Future<void> printPdf(pw.Document pdf) async {
    try {
      dismissAllAppLoader();
      await Get.context!.printer.printInvoice(
        brandName: appPref.user!.brandName ?? '',
        businessName: appPref.selectedOutlet!.businessName ?? '',
        address: appPref.user!.address ?? '',
        city: appPref.user!.city ?? '',
        zipcode: appPref.user!.zipcode ?? '',
        state: appPref.user!.state ?? '',
        orderFrom: orderFrom.value,
        customerName: customerName.value,
        paymentMode: paymentMode.value,
        date: date.value,
        time: time.value,
        fssaiNumber: appPref.selectedOutlet!.fssaiNumber ?? '',
        gstinNumber: appPref.selectedOutlet!.gstinNumber ?? '',
        invoiceNo: invoiceNo.value,
        tableNumber: tableNumber.value,
        items: itemList,
        subtotal: subtotal,
        totalTax: totalTax,
        serviceCharge: serviceCharge.value,
        discount: discount.value,
        totalAmount: totalAmount,
        upiId: appPref.selectedOutlet!.upiId ?? '',
      );
      showSuccess(description: 'Invoice printed successfully');
    } catch (e) {
      dismissAllAppLoader();
      debugPrint('Failed to print PDF: $e');
      showError(description: 'Failed to print PDF: $e');
    }
  }

  Future<File?> _savePdf(
    pw.Document pdf, {
    bool notify = true,
    int? notificationId,
  }) async {
    try {
      final bytes = await pdf.save();
      if (bytes.isEmpty) {
        showError(description: 'PDF generation failed - empty document');
        return null;
      }

      final name = _sanitizeFileName(invoiceNo.value);
      final fileName = 'invoice-$name.pdf';

      final file = await FileDownloadService.instance.saveBytes(
        bytes: bytes,
        fileName: fileName,
        preferredDirectory: appPref.downloadPath,
        notify: notify,
        notificationId: notificationId,
        notificationTitle: 'Invoice $name downloaded',
        notificationBody: '$fileName saved to Downloads',
      );

      if (file == null) {
        showError(description: 'Failed to save PDF file');
      }
      return file;
    } catch (e) {
      showError(description: 'Failed to save PDF: $e');
      return null;
    }
  }

  bool _autoWhatsAppDone = false;

  /// Auto-shares the invoice PDF + message on WhatsApp right after a new
  /// order is billed ("Auto WhatsApp on create order" setting).
  void _scheduleAutoWhatsApp(Map? args) {
    if (_autoWhatsAppDone || args?['autoWhatsApp'] != true) return;
    if (!appPref.autoWhatsAppOnCreateOrder) return;
    _autoWhatsAppDone = true;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (isClosed) return;
      openWhatsApp(customerPhone.value, message: _autoOrderMessage());
    });
  }

  String _autoOrderMessage() {
    final outlet = appPref.selectedOutlet?.businessName ?? '';
    final name = customerName.value.trim();
    return [
      name.isNotEmpty ? 'Hi $name,' : 'Hi,',
      outlet.isNotEmpty
          ? 'Thank you for your order at $outlet!'
          : 'Thank you for your order!',
      if (invoiceNo.value.isNotEmpty) 'Bill No: ${invoiceNo.value}',
      'Total: Rs ${totalAmount.toStringAsFixed(2)}',
      'Please find your invoice attached.',
    ].join('\n');
  }

  /// True when the WhatsApp app (or WhatsApp Business) can handle links.
  Future<bool> _isWhatsAppInstalled() async {
    try {
      return await canLaunchUrl(Uri.parse('whatsapp://send?phone=91'));
    } catch (_) {
      return false;
    }
  }

  /// Fallback when WhatsApp is not installed: opens WhatsApp Web on the
  /// customer's chat with the message filled in. A web link cannot carry a
  /// file, so on Windows the PDF is copied to the clipboard (Ctrl+V in the
  /// chat attaches it); elsewhere it is saved to Downloads.
  Future<void> _shareViaWhatsAppWeb(
    String phone,
    String message,
    File file,
  ) async {
    var copied = false;
    File? saved;
    if (Platform.isWindows) {
      try {
        final escaped = file.path.replaceAll("'", "''");
        final r = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          "Set-Clipboard -Path '$escaped'",
        ]).timeout(const Duration(seconds: 8));
        copied = r.exitCode == 0;
      } catch (_) {}
    }
    if (!copied) saved = await _savePdf(pdf, notify: false);

    final uri = Uri.parse(
      'https://web.whatsapp.com/send?phone=$phone'
      '&text=${Uri.encodeComponent(message)}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      showError(description: 'Could not open WhatsApp Web');
      return;
    }
    showSuccess(
      description: copied
          ? 'Opened WhatsApp Web — invoice PDF copied. Press Ctrl+V in the chat to attach it, then Send.'
          : saved != null
          ? 'Opened WhatsApp Web — attach the invoice PDF from ${saved.path}'
          : 'Opened WhatsApp Web.',
    );
  }

  Future<void> openWhatsApp(String phoneNumber, {String? message}) async {
    try {
      dismissAllAppLoader();
      final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
      final phone = digits.length >= 10
          ? '91${digits.substring(digits.length - 10)}'
          : '';
      if (phone.isEmpty) {
        showError(description: 'Customer phone number is missing in invoice');
        return;
      }

      final invoiceMessage =
          message ??
          'Invoice ${invoiceNo.value}\n'
              'Customer: ${customerName.value}\n'
              'Phone: $phone\n'
              'Total: Rs ${totalAmount.toStringAsFixed(2)}\n'
              'Date: ${date.value} ${time.value}';

      // Build PDF in temp only (loader only while building — never while the
      // share sheet / browser is open, so it can't get stuck).
      File? file;
      Uint8List? bytes;
      var installed = true;
      await _withLoader(() async {
        _buildPdfDocument();
        final b = await pdf.save();
        if (b.isEmpty) return;
        final name = _sanitizeFileName(invoiceNo.value);
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}${Platform.pathSeparator}invoice-$name.pdf');
        await f.writeAsBytes(b, flush: true);
        bytes = b;
        file = f;
        installed = await _isWhatsAppInstalled();
      });
      if (file == null || bytes == null) {
        showError(description: 'PDF generation failed - empty document');
        return;
      }

      if (!installed) {
        await _shareViaWhatsAppWeb(phone, invoiceMessage, file!);
        return;
      }

      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file!.path, mimeType: 'application/pdf')],
            text: invoiceMessage,
            subject: 'Invoice ${invoiceNo.value}',
            title: 'Invoice ${invoiceNo.value}',
          ),
        );
      } on UnimplementedError {
        await Printing.sharePdf(
          bytes: bytes!,
          filename: file!.uri.pathSegments.last,
        );
      }
    } catch (e) {
      showError(description: 'Failed to share invoice on WhatsApp: $e');
    } finally {
      dismissAllAppLoader();
    }
  }

  Future<void> sharePdf(pw.Document pdf) async {
    try {
      final bytes = await pdf.save();
      if (bytes.isEmpty) {
        showError(description: 'PDF generation failed - empty document');
        return;
      }
      final name = _sanitizeFileName(invoiceNo.value);
      final fileName = 'invoice-$name.pdf';

      // `Printing.sharePdf` just opens the PDF in the default viewer on
      // Windows, so use the native Windows share sheet via share_plus instead.
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);

      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'application/pdf')],
            subject: 'Invoice ${invoiceNo.value}',
            title: 'Invoice ${invoiceNo.value}',
          ),
        );
      } on UnimplementedError {
        // Older Windows without the share UI — fall back to opening the file.
        await Printing.sharePdf(bytes: bytes, filename: fileName);
      }
    } catch (e) {
      showError(description: 'Failed to share PDF: $e');
    }
  }

  pw.Widget _buildDottedLine() {
    return pw.Container(
      height: 1,
      child: pw.LayoutBuilder(
        builder: (context, constraints) {
          final dashWidth = 4.0;
          final dashSpace = 3.0;
          final dashCount = (constraints!.maxWidth / (dashWidth + dashSpace))
              .floor();

          return pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: List.generate(dashCount, (_) {
              return pw.Container(
                width: dashWidth,
                height: 1,
                color: PdfColors.grey400,
              );
            }),
          );
        },
      ),
    );
  }

  @override
  void onInit() {
    super.onInit();
    getUserDetails();
    getItemList();
  }
}
