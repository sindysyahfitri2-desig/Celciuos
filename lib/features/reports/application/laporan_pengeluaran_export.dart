import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/data/owner_profile_store.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Ekspor PDF & Excel khusus Laporan Pengeluaran (Pengeluaran Kas Laci + Pembelian Stok/Restock).
class LaporanPengeluaranExport {
  LaporanPengeluaranExport._();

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

  static String _fmtDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw.trim();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $h:$min';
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
    required List<Map<String, dynamic>> kasKeluarRows,
    required List<Map<String, dynamic>> restockRows,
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
    final docNo = 'LPK-CC/$y4/$m2/$d2';

    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final totalKasKeluar = kasKeluarRows.fold<double>(
      0,
      (s, r) => s + _num(r['jumlah'] ?? r['nominal']),
    );
    final totalRestock = restockRows.fold<double>(
      0,
      (s, r) => s + _num(r['total_harga'] ?? r['harga_beli']),
    );
    final totalGabungan = totalKasKeluar + totalRestock;

    final navyPdf = PdfColor.fromInt(0xFF0B2540);
    final redPdf = PdfColor.fromInt(0xFFDC2626);
    final amberPdf = PdfColor.fromInt(0xFFD97706);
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
      double size = 7.6,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4.5),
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
                  'LAPORAN PENGELUARAN OPERASIONAL & RESTOCK CELCIOUS COFFEE',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 11.2,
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
            '1. RINGKASAN TOTAL PENGELUARAN',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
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
                  cellText('Kategori Pengeluaran', bold: true, color: PdfColors.white),
                  cellText('Total Nominal', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Pengeluaran Operasional Kas Laci (${kasKeluarRows.length} catatan)'),
                  cellText(_rupiah(totalKasKeluar), align: pw.TextAlign.right, bold: true, color: redPdf),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Pembelian / Restock Bahan Baku (${restockRows.length} mutasi)'),
                  cellText(_rupiah(totalRestock), align: pw.TextAlign.right, bold: true, color: amberPdf),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('TOTAL PENGELUARAN TERCATAT', bold: true, color: navyPdf),
                  cellText(_rupiah(totalGabungan), align: pw.TextAlign.right, bold: true, color: redPdf),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 14),
          pw.Text(
            '2. RINCIAN PENGELUARAN KAS LACI',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 6),
          if (kasKeluarRows.isEmpty)
            pw.Text(
              'Tidak ada pengeluaran kas laci tercatat pada periode ini.',
              style: pw.TextStyle(fontSize: 8, color: mutedPdf),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(1.3),
                2: pw.FlexColumnWidth(1.1),
                3: pw.FlexColumnWidth(2.2),
                4: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Waktu', bold: true, color: PdfColors.white),
                    cellText('Kasir', bold: true, color: PdfColors.white),
                    cellText('Keterangan', bold: true, color: PdfColors.white),
                    cellText('Nominal', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < kasKeluarRows.length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: i.isOdd ? zebraBg : PdfColors.white),
                    children: [
                      cellText('${i + 1}', align: pw.TextAlign.center),
                      cellText(_fmtDateTime((kasKeluarRows[i]['waktu'] ?? kasKeluarRows[i]['tanggal'])?.toString())),
                      cellText('${kasKeluarRows[i]['kasir'] ?? 'Kasir'}'),
                      cellText('${kasKeluarRows[i]['keterangan'] ?? '-'}', bold: true),
                      cellText(
                        _rupiah(_num(kasKeluarRows[i]['jumlah'] ?? kasKeluarRows[i]['nominal'])),
                        align: pw.TextAlign.right,
                        bold: true,
                        color: redPdf,
                      ),
                    ],
                  ),
              ],
            ),

          pw.SizedBox(height: 14),
          pw.Text(
            '3. RINCIAN PEMBELIAN / RESTOCK BAHAN BAKU',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 6),
          if (restockRows.isEmpty)
            pw.Text(
              'Tidak ada catatan pembelian / restock bahan baku pada periode ini.',
              style: pw.TextStyle(fontSize: 8, color: mutedPdf),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(1.8),
                3: pw.FlexColumnWidth(1.0),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Tanggal', bold: true, color: PdfColors.white),
                    cellText('Bahan Baku', bold: true, color: PdfColors.white),
                    cellText('Jumlah', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Supplier', bold: true, color: PdfColors.white),
                    cellText('Total Biaya', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < restockRows.length; i++)
                  () {
                    final r = restockRows[i];
                    final nama = (r['bahan_baku'] is Map
                            ? r['bahan_baku']['nama_bahan_baku']
                            : r['nama_bahan_baku'])
                        ?.toString() ??
                        'Bahan Baku';
                    final sat = (r['satuan'] ??
                            (r['bahan_baku'] is Map ? r['bahan_baku']['satuan'] : ''))
                        .toString();
                    final qty = _num(r['jumlah']);
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: i.isOdd ? zebraBg : PdfColors.white),
                      children: [
                        cellText('${i + 1}', align: pw.TextAlign.center),
                        cellText(_fmtDateTime((r['created_at'] ?? r['tanggal'])?.toString())),
                        cellText(nama, bold: true),
                        cellText('${qty % 1 == 0 ? qty.toInt() : qty.toStringAsFixed(1)} $sat', align: pw.TextAlign.right),
                        cellText('${r['supplier'] ?? '-'}', color: mutedPdf),
                        cellText(
                          _rupiah(_num(r['total_harga'] ?? r['harga_beli'])),
                          align: pw.TextAlign.right,
                          bold: true,
                          color: amberPdf,
                        ),
                      ],
                    );
                  }(),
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
    required List<Map<String, dynamic>> kasKeluarRows,
    required List<Map<String, dynamic>> restockRows,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
    final bytes = await buildPdfBytes(
      kasKeluarRows: kasKeluarRows,
      restockRows: restockRows,
      labelPeriode: labelPeriode,
      logoBytes: logoBytes,
    );
    await _saveBytes(
      name: 'Laporan_Pengeluaran_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'pdf',
      mime: MimeType.pdf,
    );
    await _catatAudit('Laporan Pengeluaran (PDF)', labelPeriode);
  }

  static Uint8List buildExcelBytes({
    required List<Map<String, dynamic>> kasKeluarRows,
    required List<Map<String, dynamic>> restockRows,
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
    const sheetName = 'Pengeluaran Kas';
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

    const colWidths = [6.0, 18.0, 16.0, 32.0, 20.0];
    for (var c = 0; c < colWidths.length; c++) {
      sheet.setColumnWidth(c, colWidths[c]);
    }

    var row = 0;
    sheet.merge(idx(0, row), idx(4, row));
    sheet.cell(idx(0, row++))
      ..value = xl.TextCellValue('LAPORAN PENGELUARAN CELCIOUS COFFEE ($labelPeriode)')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    row++;

    const headers = ['No', 'Waktu', 'Kasir', 'Keterangan', 'Nominal'];
    for (var c = 0; c < headers.length; c++) {
      sheet.cell(idx(c, row))
        ..value = xl.TextCellValue(headers[c])
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: navyHex, fg: whiteHex);
    }
    row++;

    var totalKas = 0.0;
    for (var i = 0; i < kasKeluarRows.length; i++) {
      final r = kasKeluarRows[i];
      final nom = _num(r['jumlah'] ?? r['nominal']);
      totalKas += nom;
      sheet.cell(idx(0, row))
        ..value = xl.IntCellValue(i + 1)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center);
      sheet.cell(idx(1, row))
        ..value = xl.TextCellValue(_fmtDateTime((r['waktu'] ?? r['tanggal'])?.toString()))
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left);
      sheet.cell(idx(2, row))
        ..value = xl.TextCellValue('${r['kasir'] ?? 'Kasir'}')
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left);
      sheet.cell(idx(3, row))
        ..value = xl.TextCellValue('${r['keterangan'] ?? '-'}')
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left);
      sheet.cell(idx(4, row))
        ..value = xl.TextCellValue(_rupiah(nom))
        ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true);
      row++;
    }

    sheet.merge(idx(0, row), idx(3, row));
    sheet.cell(idx(0, row))
      ..value = xl.TextCellValue('TOTAL PENGELUARAN KAS LACI')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    sheet.cell(idx(4, row))
      ..value = xl.TextCellValue(_rupiah(totalKas))
      ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
    row += 2;

    sheet.cell(idx(3, row))
      ..value = xl.TextCellValue('Langkat, $longDate — ($ownerName)')
      ..cellStyle = xl.CellStyle(bold: true, fontSize: 10);

    // Sheet 2: Belanja Restock
    final restockSheet = excel['Belanja Stok'];
    const rWidths = [6.0, 18.0, 24.0, 14.0, 18.0, 20.0];
    for (var c = 0; c < rWidths.length; c++) {
      restockSheet.setColumnWidth(c, rWidths[c]);
    }
    var rRow = 0;
    restockSheet.merge(idx(0, rRow), idx(5, rRow));
    restockSheet.cell(idx(0, rRow++))
      ..value = xl.TextCellValue('PEMBELIAN / RESTOCK BAHAN BAKU ($labelPeriode)')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    rRow++;
    const rHeaders = ['No', 'Tanggal', 'Bahan Baku', 'Jumlah', 'Supplier', 'Total Biaya'];
    for (var c = 0; c < rHeaders.length; c++) {
      restockSheet.cell(idx(c, rRow))
        ..value = xl.TextCellValue(rHeaders[c])
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: navyHex, fg: whiteHex);
    }
    rRow++;
    var totalRestock = 0.0;
    for (var i = 0; i < restockRows.length; i++) {
      final r = restockRows[i];
      final nama = (r['bahan_baku'] is Map
              ? r['bahan_baku']['nama_bahan_baku']
              : r['nama_bahan_baku'])
          ?.toString() ??
          'Bahan Baku';
      final sat = (r['satuan'] ??
              (r['bahan_baku'] is Map ? r['bahan_baku']['satuan'] : ''))
          .toString();
      final qty = _num(r['jumlah']);
      final biaya = _num(r['total_harga'] ?? r['harga_beli']);
      totalRestock += biaya;
      restockSheet.cell(idx(0, rRow))
        ..value = xl.IntCellValue(i + 1)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Center);
      restockSheet.cell(idx(1, rRow))
        ..value = xl.TextCellValue(_fmtDateTime((r['created_at'] ?? r['tanggal'])?.toString()))
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left);
      restockSheet.cell(idx(2, rRow))
        ..value = xl.TextCellValue(nama)
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left, bold: true);
      restockSheet.cell(idx(3, rRow))
        ..value = xl.TextCellValue('${qty % 1 == 0 ? qty.toInt() : qty.toStringAsFixed(1)} $sat')
        ..cellStyle = cellStyle(xl.HorizontalAlign.Right);
      restockSheet.cell(idx(4, rRow))
        ..value = xl.TextCellValue('${r['supplier'] ?? '-'}')
        ..cellStyle = cellStyle(xl.HorizontalAlign.Left);
      restockSheet.cell(idx(5, rRow))
        ..value = xl.TextCellValue(_rupiah(biaya))
        ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true);
      rRow++;
    }
    restockSheet.merge(idx(0, rRow), idx(4, rRow));
    restockSheet.cell(idx(0, rRow))
      ..value = xl.TextCellValue('TOTAL BELANJA RESTOCK')
      ..cellStyle = cellStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    restockSheet.cell(idx(5, rRow))
      ..value = xl.TextCellValue(_rupiah(totalRestock))
      ..cellStyle = cellStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);

    final encoded = excel.encode();
    if (encoded == null) throw Exception('File Excel pengeluaran gagal dibuat.');
    return Uint8List.fromList(encoded);
  }

  static Future<void> exportExcel({
    required List<Map<String, dynamic>> kasKeluarRows,
    required List<Map<String, dynamic>> restockRows,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final bytes = buildExcelBytes(
      kasKeluarRows: kasKeluarRows,
      restockRows: restockRows,
      labelPeriode: labelPeriode,
    );
    await _saveBytes(
      name: 'Laporan_Pengeluaran_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'xlsx',
      mime: MimeType.microsoftExcel,
    );
    await _catatAudit('Laporan Pengeluaran (Excel)', labelPeriode);
  }
}
