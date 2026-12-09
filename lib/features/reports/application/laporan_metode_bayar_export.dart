import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/data/owner_profile_store.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Satu baris ringkasan per metode pembayaran (Tunai / QRIS / Transfer / dll).
class PaymentMethodSummaryRow {
  const PaymentMethodSummaryRow({
    required this.metode,
    required this.isCash,
    required this.transactionCount,
    required this.totalNominal,
  });

  final String metode;
  final bool isCash;
  final int transactionCount;
  final double totalNominal;
}

/// Ekspor PDF & Excel khusus Laporan Metode Pembayaran.
class LaporanMetodeBayarExport {
  LaporanMetodeBayarExport._();

  static const _bulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0.0;
  }

  static String _rupiah(num value) =>
      CelciousReportExport.formatRupiah(value);

  static bool isCashMethod(String name) {
    final l = name.toLowerCase();
    return l.contains('cash') || l.contains('tunai');
  }

  /// Mengagregasi data `GET laporan` (`ringkasan.rincian_metode` dan fallback `transaksi`).
  static List<PaymentMethodSummaryRow> aggregateFromLaporanData(
    Map<String, dynamic> lapData,
  ) {
    final ringkasan = lapData['ringkasan'] is Map
        ? Map<String, dynamic>.from(lapData['ringkasan'] as Map)
        : <String, dynamic>{};
    final rincianRaw =
        (ringkasan['rincian_metode'] as List? ?? const []).whereType<Map>();

    final rows = <PaymentMethodSummaryRow>[];
    for (final m in rincianRaw) {
      final nama = (m['nama_metode'] ?? m['metode'] ?? 'Lainnya')
          .toString()
          .trim();
      final nom = _num(m['total_nominal']);
      final cnt = int.tryParse('${m['total_transaksi'] ?? 0}') ?? 0;
      if (cnt > 0 || nom > 0) {
        rows.add(
          PaymentMethodSummaryRow(
            metode: nama.isEmpty ? 'Lainnya' : nama,
            isCash: isCashMethod(nama),
            transactionCount: cnt,
            totalNominal: nom,
          ),
        );
      }
    }

    if (rows.isNotEmpty) {
      rows.sort((a, b) => b.totalNominal.compareTo(a.totalNominal));
      return rows;
    }

    // Fallback: hitung langsung dari daftar transaksi lunas
    final trxRaw = (lapData['transaksi'] as List? ?? const []).whereType<Map>();
    final counts = <String, int>{};
    final totals = <String, double>{};
    for (final t in trxRaw) {
      final status = (t['status_bayar'] ?? '').toString().toLowerCase();
      if (status.isNotEmpty && status != 'lunas') continue;
      final nama = ((t['metode_pembayaran'] is Map
                  ? t['metode_pembayaran']['nama_metode']
                  : null) ??
              (t['midtrans_order_id'] != null ? 'QRIS' : 'Cash'))
          .toString()
          .trim();
      final key = nama.isEmpty ? 'Cash' : nama;
      counts[key] = (counts[key] ?? 0) + 1;
      totals[key] = (totals[key] ?? 0) + _num(t['total']);
    }

    final fallback = [
      for (final e in totals.entries)
        PaymentMethodSummaryRow(
          metode: e.key,
          isCash: isCashMethod(e.key),
          transactionCount: counts[e.key] ?? 0,
          totalNominal: e.value,
        ),
    ]..sort((a, b) => b.totalNominal.compareTo(a.totalNominal));
    return fallback;
  }

  static Future<void> _saveBytes({
    required String name,
    required Uint8List bytes,
    required String ext,
    required MimeType mime,
  }) async {
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: name,
        bytes: bytes,
        fileExtension: ext,
        mimeType: mime,
      );
      return;
    }
    try {
      await FileSaver.instance.saveAs(
        name: name,
        bytes: bytes,
        fileExtension: ext,
        mimeType: mime,
      );
    } on UnimplementedError {
      await FileSaver.instance.saveFile(
        name: name,
        bytes: bytes,
        fileExtension: ext,
        mimeType: mime,
      );
    }
  }

  static Future<void> _catatAudit(String jenis, String periode) async {
    try {
      await ApiService.post('laporan', {
        'jenis_laporan': jenis,
        'periode': periode,
      });
    } catch (_) {}
  }

  static pw.Widget _fallbackLogo() {
    return pw.Container(
      width: 52,
      height: 52,
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF39648B),
        shape: pw.BoxShape.circle,
      ),
      alignment: pw.Alignment.center,
      child: pw.Text(
        'CELCIOUS\nCOFFEE',
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 7,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static Future<Uint8List> buildPdfBytes({
    required List<PaymentMethodSummaryRow> methods,
    required String labelPeriode,
    Uint8List? logoBytes,
    String? ownerNameOverride,
    DateTime? printedAt,
  }) async {
    final now = printedAt ?? DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final longDate = '${now.day} ${_bulan[now.month - 1]} $y4';
    final docNo = 'LMP-CC/$y4/$m2/$d2';

    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final totalTrx = methods.fold<int>(0, (s, m) => s + m.transactionCount);
    final totalOmzet = methods.fold<double>(0, (s, m) => s + m.totalNominal);
    final totalTunai = methods
        .where((m) => m.isCash)
        .fold<double>(0, (s, m) => s + m.totalNominal);
    final totalNonTunai = totalOmzet - totalTunai;

    final navyPdf = PdfColor.fromInt(0xFF0B2540);
    final greenPdf = PdfColor.fromInt(0xFF0F9D75);
    final bluePdf = PdfColor.fromInt(0xFF0B6285);
    final mutedPdf = PdfColor.fromInt(0xFF64788B);
    final borderPdf = PdfColor.fromInt(0xFFCBD5E1);
    final zebraBg = PdfColor.fromInt(0xFFF8FAFC);
    final softBg = PdfColor.fromInt(0xFFEEF5FB);

    pw.Widget logoWidget;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      try {
        logoWidget = pw.ClipOval(
          child: pw.Container(
            width: 52,
            height: 52,
            child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.cover),
          ),
        );
      } catch (_) {
        logoWidget = _fallbackLogo();
      }
    } else {
      logoWidget = _fallbackLogo();
    }

    pw.Widget cellText(
      String text, {
      pw.TextAlign align = pw.TextAlign.left,
      bool bold = false,
      PdfColor? color,
      double size = 7.8,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.black,
          ),
        ),
      );
    }

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 26),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: borderPdf, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Dokumen Sah Internal Celcious Coffee | $docNo',
                style: pw.TextStyle(fontSize: 7.4, color: mutedPdf),
              ),
              pw.Text(
                'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 7.4, color: mutedPdf),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              logoWidget,
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      kCelciousStoreName,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: navyPdf,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      kCelciousAddress,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 8.5, color: mutedPdf),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      kCelciousContact,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 8.5, color: mutedPdf),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 64),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Divider(color: navyPdf, thickness: 1.5),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'LAPORAN REKAP METODE PEMBAYARAN CELCIOUS COFFEE',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 11.4,
                    fontWeight: pw.FontWeight.bold,
                    color: navyPdf,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Periode $labelPeriode  |  Dicetak: $longDate',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: mutedPdf,
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 14),
          pw.Text(
            '1. RINGKASAN TUNAI VS NON-TUNAI',
            style: pw.TextStyle(fontSize: 9.6, fontWeight: pw.FontWeight.bold, color: navyPdf),
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: borderPdf, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.3),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navyPdf),
                children: [
                  cellText('Indikator Pembayaran', bold: true, color: PdfColors.white),
                  cellText('Total', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Total Transaksi Lunas'),
                  cellText('$totalTrx Transaksi', align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Total Pembayaran Tunai (Cash)'),
                  cellText(_rupiah(totalTunai), align: pw.TextAlign.right, bold: true, color: greenPdf),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Total Pembayaran Non-Tunai (QRIS / Digital)'),
                  cellText(_rupiah(totalNonTunai), align: pw.TextAlign.right, bold: true, color: bluePdf),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('TOTAL PENDAPATAN KESELURUHAN', bold: true, color: navyPdf),
                  cellText(_rupiah(totalOmzet), align: pw.TextAlign.right, bold: true, color: navyPdf),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 14),
          pw.Text(
            '2. RINCIAN PER METODE PEMBAYARAN',
            style: pw.TextStyle(fontSize: 9.6, fontWeight: pw.FontWeight.bold, color: navyPdf),
          ),
          pw.SizedBox(height: 6),
          if (methods.isEmpty)
            pw.Text(
              'Belum ada transaksi lunas pada periode ini.',
              style: pw.TextStyle(fontSize: 8, color: mutedPdf),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(2.0),
                2: pw.FlexColumnWidth(1.2),
                3: pw.FixedColumnWidth(64),
                4: pw.FixedColumnWidth(58),
                5: pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Metode Pembayaran', bold: true, color: PdfColors.white),
                    cellText('Jenis', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Transaksi', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Porsi (%)', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Total Nominal', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < methods.length; i++)
                  () {
                    final m = methods[i];
                    final pct = totalOmzet > 0
                        ? ((m.totalNominal / totalOmzet) * 100).toStringAsFixed(1)
                        : '0.0';
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: i.isOdd ? zebraBg : PdfColors.white),
                      children: [
                        cellText('${i + 1}', align: pw.TextAlign.center),
                        cellText(m.metode, bold: true),
                        cellText(
                          m.isCash ? 'Tunai' : 'Non-Tunai',
                          align: pw.TextAlign.center,
                          color: m.isCash ? greenPdf : bluePdf,
                          bold: true,
                        ),
                        cellText('${m.transactionCount} Trx', align: pw.TextAlign.center),
                        cellText('$pct%', align: pw.TextAlign.right),
                        cellText(_rupiah(m.totalNominal), align: pw.TextAlign.right, bold: true),
                      ],
                    );
                  }(),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: softBg),
                  children: [
                    cellText(''),
                    cellText('TOTAL KESELURUHAN', bold: true, color: navyPdf),
                    cellText(''),
                    cellText('$totalTrx Trx', align: pw.TextAlign.center, bold: true, color: navyPdf),
                    cellText('100%', align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText(_rupiah(totalOmzet), align: pw.TextAlign.right, bold: true, color: navyPdf),
                  ],
                ),
              ],
            ),

          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Mengetahui :', style: pw.TextStyle(fontSize: 8.8, color: navyPdf)),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('Langkat, $longDate', style: pw.TextStyle(fontSize: 8.8, color: navyPdf)),
                  pw.SizedBox(height: 36),
                  pw.Text('($ownerName)', style: pw.TextStyle(fontSize: 8.8, fontWeight: pw.FontWeight.bold, color: navyPdf)),
                  pw.Text('Owner', style: pw.TextStyle(fontSize: 8, color: mutedPdf)),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> exportPdf({
    required List<PaymentMethodSummaryRow> methods,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
    final bytes = await buildPdfBytes(
      methods: methods,
      labelPeriode: labelPeriode,
      logoBytes: logoBytes,
    );
    await _saveBytes(
      name: 'Laporan_Metode_Pembayaran_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'pdf',
      mime: MimeType.pdf,
    );
    await _catatAudit('Laporan Metode Pembayaran (PDF)', labelPeriode);
  }

  static Uint8List buildExcelBytes({
    required List<PaymentMethodSummaryRow> methods,
    required String labelPeriode,
    String? ownerNameOverride,
    DateTime? printedAt,
  }) {
    final now = printedAt ?? DateTime.now();
    final longDate = '${now.day} ${_bulan[now.month - 1]} ${now.year}';
    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final excel = xl.Excel.createExcel();
    const sheetName = 'Metode Pembayaran';
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    final navyHex = xl.ExcelColor.fromHexString('FF0B2540');
    final subBgHex = xl.ExcelColor.fromHexString('FFEDF4FA');
    final whiteHex = xl.ExcelColor.fromHexString('FFFFFFFF');
    final thinBorder = xl.Border(
      borderStyle: xl.BorderStyle.Thin,
      borderColorHex: xl.ExcelColor.fromHexString('FF8EA4B8'),
    );

    xl.CellIndex idx(int col, int row) =>
        xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row);

    xl.CellStyle cellStyle(xl.HorizontalAlign align, {bool bold = false, xl.ExcelColor? bg, xl.ExcelColor? fg}) =>
        xl.CellStyle(
          bold: bold,
          fontSize: 10,
          horizontalAlign: align,
          verticalAlign: xl.VerticalAlign.Center,
          backgroundColorHex: bg ?? xl.ExcelColor.none,
          fontColorHex: fg ?? navyHex,
          leftBorder: thinBorder,
          rightBorder: thinBorder,
          topBorder: thinBorder,
          bottomBorder: thinBorder,
        );

    const widths = [6.0, 22.0, 14.0, 16.0, 12.0, 20.0];
    for (var c = 0; c < widths.length; c++) {
      sheet.setColumnWidth(c, widths[c]);
    }

    var row = 0;
    sheet.merge(idx(0, row), idx(5, row));
    sheet.cell(idx(0, row++))
      ..value = xl.TextCellValue('LAPORAN METODE PEMBAYARAN CELCIOUS COFFEE ($labelPeriode)')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    row++;

    const headers = ['No', 'Metode Pembayaran', 'Jenis', 'Jumlah Transaksi', 'Porsi (%)', 'Total Nominal'];
    for (var c = 0; c < headers.length; c++) {
      sheet.cell(idx(c, row))
        ..value = xl.TextCellValue(headers[c])
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: navyHex, fg: whiteHex);
    }
    row++;

    final totalTrx = methods.fold<int>(0, (s, m) => s + m.transactionCount);
    final totalOmzet = methods.fold<double>(0, (s, m) => s + m.totalNominal);

    for (var i = 0; i < methods.length; i++) {
      final m = methods[i];
      final pct = totalOmzet > 0
          ? '${((m.totalNominal / totalOmzet) * 100).toStringAsFixed(1)}%'
          : '0.0%';
      sheet.cell(idx(0, row))
        ..value = xl.IntCellValue(i + 1)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center);
      sheet.cell(idx(1, row))
        ..value = xl.TextCellValue(m.metode)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left, bold: true);
      sheet.cell(idx(2, row))
        ..value = xl.TextCellValue(m.isCash ? 'Tunai' : 'Non-Tunai')
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center);
      sheet.cell(idx(3, row))
        ..value = xl.IntCellValue(m.transactionCount)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center);
      sheet.cell(idx(4, row))
        ..value = xl.TextCellValue(pct)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Right);
      sheet.cell(idx(5, row))
        ..value = xl.TextCellValue(_rupiah(m.totalNominal))
        ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true);
      row++;
    }

    sheet.merge(idx(0, row), idx(2, row));
    sheet.cell(idx(0, row))
      ..value = xl.TextCellValue('TOTAL KESELURUHAN')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    sheet.cell(idx(3, row))
      ..value = xl.TextCellValue('$totalTrx Trx')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    sheet.cell(idx(4, row))
      ..value = xl.TextCellValue('100%')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
    sheet.cell(idx(5, row))
      ..value = xl.TextCellValue(_rupiah(totalOmzet))
      ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
    row += 2;

    sheet.cell(idx(3, row))
      ..value = xl.TextCellValue('Langkat, $longDate — ($ownerName)')
      ..cellStyle = xl.CellStyle(bold: true, fontSize: 10);

    final encoded = excel.encode();
    if (encoded == null) throw Exception('File Excel metode bayar gagal dibuat.');
    return Uint8List.fromList(encoded);
  }

  static Future<void> exportExcel({
    required List<PaymentMethodSummaryRow> methods,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final bytes = buildExcelBytes(
      methods: methods,
      labelPeriode: labelPeriode,
    );
    await _saveBytes(
      name: 'Laporan_Metode_Pembayaran_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'xlsx',
      mime: MimeType.microsoftExcel,
    );
    await _catatAudit('Laporan Metode Pembayaran (Excel)', labelPeriode);
  }
}
