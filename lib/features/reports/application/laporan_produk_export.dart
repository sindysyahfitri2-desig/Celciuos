import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/data/owner_profile_store.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Ekspor PDF & Excel khusus Laporan Penjualan & Analisis Produk (Best Seller,
/// Slow Moving, Omzet, Estimasi HPP Resep, dan Estimasi Laba).
/// Dipisahkan dari Laporan Manajemen Stok (Bahan Baku & Kontrol Stok).
class LaporanProdukExport {
  LaporanProdukExport._();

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

  static String _angka(num value) {
    final neg = value < 0;
    final abs = value.abs();
    if (abs % 1 == 0) {
      final str = abs.toInt().toString().replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]}.',
      );
      return '${neg ? '-' : ''}$str';
    }
    return '${neg ? '-' : ''}${abs.toStringAsFixed(1)}';
  }

  static String _rupiah(num value) {
    final neg = value < 0;
    final str = value.abs().round().toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return '${neg ? '-' : ''}Rp. $str';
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
    required Map<String, dynamic> laporan,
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
    final docNo = 'LP-CC/$y4/$m2/$d2';

    final toko = (laporan['toko'] as Map?) ?? {};
    final storeName = (toko['nama_toko']?.toString().trim().isNotEmpty == true)
        ? toko['nama_toko'].toString().trim().toUpperCase()
        : kCelciousStoreName;
    final address = (toko['alamat']?.toString().trim().isNotEmpty == true)
        ? toko['alamat'].toString().trim()
        : kCelciousAddress;
    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final ringkasan = (laporan['ringkasan'] as Map?) ?? {};
    final terlaris = (laporan['produk_terlaris'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final kurangLaku = (laporan['produk_kurang_laku'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final totalTerjual = terlaris.fold<double>(
      0,
      (s, p) => s + _num(p['total_terjual']),
    );
    final totalOmzet = terlaris.fold<double>(
      0,
      (s, p) => s + _num(p['total_omzet']),
    ) + kurangLaku.fold<double>(0, (s, p) => s + _num(p['total_omzet']));
    final totalHpp = terlaris.fold<double>(
      0,
      (s, p) => s + _num(p['estimasi_hpp']),
    ) + kurangLaku.fold<double>(0, (s, p) => s + _num(p['estimasi_hpp']));
    final totalLaba = totalOmzet - totalHpp;
    final itemRingkasan = _num(ringkasan['total_item_terjual']);
    final porsiDisplay = totalTerjual > 0 ? totalTerjual : itemRingkasan;

    final navyPdf = PdfColor.fromInt(0xFF0B2540);
    final greenPdf = PdfColor.fromInt(0xFF0F9D75);
    final amberPdf = PdfColor.fromInt(0xFFD97706);
    final redPdf = PdfColor.fromInt(0xFFDC2626);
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

    pw.Widget sectionTitle(String text, {String? subtitle}) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Container(width: 3.5, height: 12, color: navyPdf),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Text(
                  text,
                  style: pw.TextStyle(
                    fontSize: 9.6,
                    fontWeight: pw.FontWeight.bold,
                    color: navyPdf,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            pw.SizedBox(height: 2),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 9.5),
              child: pw.Text(
                subtitle,
                style: pw.TextStyle(fontSize: 7.6, color: mutedPdf),
              ),
            ),
          ],
        ],
      ),
    );

    pw.Widget kpiBox({
      required String label,
      required String value,
      required String sub,
      required PdfColor accent,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: zebraBg,
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: borderPdf, width: 0.7),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: 7.2,
                  fontWeight: pw.FontWeight.bold,
                  color: mutedPdf,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 10.2,
                  fontWeight: pw.FontWeight.bold,
                  color: accent,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                sub,
                style: pw.TextStyle(fontSize: 6.8, color: mutedPdf),
              ),
            ],
          ),
        ),
      );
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
          // KOP SURAT RESMI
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
                      storeName,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: navyPdf,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      address,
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
                  'LAPORAN PENJUALAN & ANALISIS PRODUK CELCIOUS COFFEE',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 11.5,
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

          // 1. RINGKASAN KINERJA PRODUK
          sectionTitle(
            '1. RINGKASAN KINERJA PENJUALAN PRODUK',
            subtitle:
                'Ringkasan volume terjual, omzet menu, estimasi HPP resep, dan estimasi laba kotor produk.',
          ),
          pw.Row(
            children: [
              kpiBox(
                label: 'PORSI TERJUAL',
                value: '${_angka(porsiDisplay)} porsi',
                sub: '${terlaris.length} varian menu terjual',
                accent: navyPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'OMZET PRODUK',
                value: _rupiah(totalOmzet),
                sub: 'Dari transaksi lunas',
                accent: PdfColor.fromInt(0xFF0B6285),
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'ESTIMASI HPP RESEP',
                value: _rupiah(totalHpp),
                sub: 'Modal pemakaian bahan',
                accent: amberPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'ESTIMASI LABA PRODUK',
                value: _rupiah(totalLaba),
                sub: totalOmzet > 0
                    ? 'Margin ${((totalLaba / totalOmzet) * 100).toStringAsFixed(1)}%'
                    : 'Margin 0%',
                accent: totalLaba >= 0 ? greenPdf : redPdf,
              ),
            ],
          ),

          // 2. RINCIAN PRODUK TERJUAL & TERLARIS
          sectionTitle(
            '2. RINCIAN PRODUK TERJUAL & TERLARIS',
            subtitle:
                'Seluruh produk yang terjual pada periode aktif, diurutkan dari porsi terbanyak beserta estimasi HPP & labanya.',
          ),
          if (terlaris.isEmpty)
            pw.Text(
              'Belum ada penjualan produk lunas pada periode ini.',
              style: pw.TextStyle(fontSize: 8, color: mutedPdf),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.4),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FixedColumnWidth(48),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.2),
                6: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Nama Produk', bold: true, color: PdfColors.white),
                    cellText('Kategori', bold: true, color: PdfColors.white),
                    cellText('Terjual', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Omzet', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Est. HPP', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Est. Laba', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < terlaris.length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i.isOdd ? zebraBg : PdfColors.white,
                    ),
                    children: [
                      cellText('${i + 1}', align: pw.TextAlign.center),
                      cellText('${terlaris[i]['nama_produk'] ?? '-'}', bold: true),
                      cellText('${terlaris[i]['kategori'] ?? '-'}', color: mutedPdf),
                      cellText('${_angka(_num(terlaris[i]['total_terjual']))}x', align: pw.TextAlign.right, bold: true),
                      cellText(_rupiah(_num(terlaris[i]['total_omzet'])), align: pw.TextAlign.right),
                      cellText(_rupiah(_num(terlaris[i]['estimasi_hpp'])), align: pw.TextAlign.right),
                      cellText(
                        _rupiah(_num(terlaris[i]['estimasi_laba'])),
                        align: pw.TextAlign.right,
                        bold: true,
                        color: greenPdf,
                      ),
                    ],
                  ),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: softBg),
                  children: [
                    cellText(''),
                    cellText('TOTAL PRODUK TERJUAL', bold: true, color: navyPdf),
                    cellText(''),
                    cellText('${_angka(totalTerjual)}x', align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText(_rupiah(totalOmzet), align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText(_rupiah(totalHpp), align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText(_rupiah(totalLaba), align: pw.TextAlign.right, bold: true, color: greenPdf),
                  ],
                ),
              ],
            ),

          // 3. PRODUK KURANG LAKU / PERLU EVALUASI
          sectionTitle(
            '3. PRODUK KURANG LAKU / PERLU EVALUASI (SLOW MOVING)',
            subtitle:
                'Menu aktif dengan penjualan rendah atau belum terjual pada periode ini untuk bahan evaluasi promo.',
          ),
          if (kurangLaku.isEmpty)
            pw.Text(
              'Semua produk aktif terjual dengan baik pada periode ini.',
              style: pw.TextStyle(
                fontSize: 8,
                color: greenPdf,
                fontWeight: pw.FontWeight.bold,
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(2.6),
                2: pw.FlexColumnWidth(1.5),
                3: pw.FixedColumnWidth(54),
                4: pw.FlexColumnWidth(1.3),
                5: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Nama Produk', bold: true, color: PdfColors.white),
                    cellText('Kategori', bold: true, color: PdfColors.white),
                    cellText('Terjual', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Omzet', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Status', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < kurangLaku.length; i++)
                  () {
                    final qty = _num(kurangLaku[i]['total_terjual']);
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(
                        color: i.isOdd ? zebraBg : PdfColors.white,
                      ),
                      children: [
                        cellText('${i + 1}', align: pw.TextAlign.center),
                        cellText('${kurangLaku[i]['nama_produk'] ?? '-'}', bold: true),
                        cellText('${kurangLaku[i]['kategori'] ?? '-'}', color: mutedPdf),
                        cellText('${_angka(qty)}x', align: pw.TextAlign.right),
                        cellText(_rupiah(_num(kurangLaku[i]['total_omzet'])), align: pw.TextAlign.right),
                        cellText(
                          qty <= 0 ? 'BELUM TERJUAL' : 'SLOW MOVING',
                          align: pw.TextAlign.center,
                          bold: true,
                          color: qty <= 0 ? redPdf : amberPdf,
                        ),
                      ],
                    );
                  }(),
              ],
            ),

          // BLOK TANDA TANGAN SEIMBANG
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'Disiapkan oleh,',
                    style: pw.TextStyle(fontSize: 8.8, color: navyPdf),
                  ),
                  pw.SizedBox(height: 40),
                  pw.Text(
                    '(Admin / Pengelola Menu)',
                    style: pw.TextStyle(
                      fontSize: 8.8,
                      fontWeight: pw.FontWeight.bold,
                      color: navyPdf,
                    ),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'Langkat, $longDate',
                    style: pw.TextStyle(fontSize: 8.8, color: navyPdf),
                  ),
                  pw.Text(
                    'Mengetahui,',
                    style: pw.TextStyle(fontSize: 8.8, color: navyPdf),
                  ),
                  pw.SizedBox(height: 30),
                  pw.Text(
                    '($ownerName)',
                    style: pw.TextStyle(
                      fontSize: 8.8,
                      fontWeight: pw.FontWeight.bold,
                      color: navyPdf,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Owner',
                    style: pw.TextStyle(fontSize: 8, color: mutedPdf),
                  ),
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
    required Map<String, dynamic> laporan,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
    final bytes = await buildPdfBytes(
      laporan: laporan,
      labelPeriode: labelPeriode,
      logoBytes: logoBytes,
    );
    await _saveBytes(
      name: 'Laporan_Penjualan_Produk_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'pdf',
      mime: MimeType.pdf,
    );
    await _catatAudit('Laporan Penjualan Produk (PDF)', labelPeriode);
  }

  static Uint8List buildExcelBytes({
    required Map<String, dynamic> laporan,
    required String labelPeriode,
    String? ownerNameOverride,
    DateTime? printedAt,
  }) {
    final now = printedAt ?? DateTime.now();
    final longDate = '${now.day} ${_bulan[now.month - 1]} ${now.year}';
    final toko = (laporan['toko'] as Map?) ?? {};
    final storeName = (toko['nama_toko']?.toString().trim().isNotEmpty == true)
        ? toko['nama_toko'].toString().trim().toUpperCase()
        : kCelciousStoreName;
    final address = (toko['alamat']?.toString().trim().isNotEmpty == true)
        ? toko['alamat'].toString().trim()
        : kCelciousAddress;
    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final terlaris = (laporan['produk_terlaris'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final kurangLaku = (laporan['produk_kurang_laku'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final excel = xl.Excel.createExcel();
    const sheetName = 'Analisis Produk';
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    final navyHex = xl.ExcelColor.fromHexString('FF0B2540');
    final subBgHex = xl.ExcelColor.fromHexString('FFEDF4FA');
    final whiteHex = xl.ExcelColor.fromHexString('FFFFFFFF');
    final thinBorder = xl.Border(
      borderStyle: xl.BorderStyle.Thin,
      borderColorHex: xl.ExcelColor.fromHexString('FF8EA4B8'),
    );
    final headerDivider = xl.Border(
      borderStyle: xl.BorderStyle.Medium,
      borderColorHex: navyHex,
    );

    xl.CellIndex idx(int col, int row) =>
        xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row);

    void writeMerged(
      int row,
      int startCol,
      int endCol,
      String text, {
      bool bold = false,
      int size = 11,
      xl.HorizontalAlign align = xl.HorizontalAlign.Center,
      xl.ExcelColor? bg,
      xl.ExcelColor? fg,
      bool bordered = false,
      xl.Border? bottomBorder,
    }) {
      if (endCol > startCol) {
        sheet.merge(idx(startCol, row), idx(endCol, row));
      }
      final style = xl.CellStyle(
        bold: bold,
        fontSize: size,
        horizontalAlign: align,
        verticalAlign: xl.VerticalAlign.Center,
        backgroundColorHex: bg ?? xl.ExcelColor.none,
        fontColorHex: fg ?? navyHex,
        leftBorder: bordered ? thinBorder : null,
        rightBorder: bordered ? thinBorder : null,
        topBorder: bordered ? thinBorder : null,
        bottomBorder: bottomBorder ?? (bordered ? thinBorder : null),
      );
      for (var c = startCol; c <= endCol; c++) {
        final cell = sheet.cell(idx(c, row));
        if (c == startCol) cell.value = xl.TextCellValue(text);
        cell.cellStyle = style;
      }
    }

    const colWidths = [7.0, 16.0, 26.0, 16.0, 15.0, 20.0, 20.0, 20.0];
    for (var c = 0; c < colWidths.length; c++) {
      sheet.setColumnWidth(c, colWidths[c]);
    }

    var row = 0;
    writeMerged(row++, 0, 7, storeName, bold: true, size: 15);
    writeMerged(row++, 0, 7, address, size: 10);
    writeMerged(row++, 0, 7, kCelciousContact, size: 10, bottomBorder: headerDivider);
    row++;
    writeMerged(
      row++,
      0,
      7,
      'LAPORAN PENJUALAN & ANALISIS PRODUK CELCIOUS COFFEE',
      bold: true,
      size: 13,
    );
    writeMerged(row++, 0, 7, 'Periode $labelPeriode', bold: true, size: 11);
    row++;

    const headers = [
      'No',
      'Kelompok',
      'Nama Produk',
      'Kategori',
      'Terjual (Porsi)',
      'Total Omzet',
      'Estimasi HPP',
      'Estimasi Laba',
    ];
    for (var c = 0; c < headers.length; c++) {
      sheet.cell(idx(c, row))
        ..value = xl.TextCellValue(headers[c])
        ..cellStyle = xl.CellStyle(
          bold: true,
          fontSize: 10,
          horizontalAlign: xl.HorizontalAlign.Center,
          verticalAlign: xl.VerticalAlign.Center,
          backgroundColorHex: navyHex,
          fontColorHex: whiteHex,
          leftBorder: thinBorder,
          rightBorder: thinBorder,
          topBorder: thinBorder,
          bottomBorder: thinBorder,
        );
    }
    row++;

    xl.CellStyle bodyStyle(xl.HorizontalAlign align, {bool bold = false, xl.ExcelColor? bg}) =>
        xl.CellStyle(
          bold: bold,
          fontSize: 10,
          horizontalAlign: align,
          verticalAlign: xl.VerticalAlign.Center,
          backgroundColorHex: bg ?? xl.ExcelColor.none,
          fontColorHex: navyHex,
          leftBorder: thinBorder,
          rightBorder: thinBorder,
          topBorder: thinBorder,
          bottomBorder: thinBorder,
        );

    final combined = <({String group, Map data})>[
      for (final p in terlaris) (group: 'Terlaris', data: p),
      for (final p in kurangLaku) (group: 'Slow Moving', data: p),
    ];

    var totalQty = 0;
    var totalOmzet = 0.0;
    var totalHpp = 0.0;
    var totalLaba = 0.0;

    if (combined.isEmpty) {
      writeMerged(
        row++,
        0,
        7,
        'Belum ada data penjualan produk pada periode ini.',
        size: 10,
        bordered: true,
      );
    } else {
      for (var i = 0; i < combined.length; i++) {
        final p = combined[i].data;
        final qty = _num(p['total_terjual']).round();
        final omzet = _num(p['total_omzet']);
        final hpp = _num(p['estimasi_hpp']);
        final laba = _num(p['estimasi_laba']);
        totalQty += qty;
        totalOmzet += omzet;
        totalHpp += hpp;
        totalLaba += laba;

        final vals = [
          xl.IntCellValue(i + 1),
          xl.TextCellValue(combined[i].group),
          xl.TextCellValue('${p['nama_produk'] ?? '-'}'),
          xl.TextCellValue('${p['kategori'] ?? '-'}'),
          xl.IntCellValue(qty),
          xl.TextCellValue(_rupiah(omzet)),
          xl.TextCellValue(_rupiah(hpp)),
          xl.TextCellValue(_rupiah(laba)),
        ];
        const aligns = [
          xl.HorizontalAlign.Center,
          xl.HorizontalAlign.Center,
          xl.HorizontalAlign.Left,
          xl.HorizontalAlign.Left,
          xl.HorizontalAlign.Center,
          xl.HorizontalAlign.Right,
          xl.HorizontalAlign.Right,
          xl.HorizontalAlign.Right,
        ];
        for (var c = 0; c < vals.length; c++) {
          sheet.cell(idx(c, row))
            ..value = vals[c]
            ..cellStyle = bodyStyle(aligns[c]);
        }
        row++;
      }

      writeMerged(
        row,
        0,
        3,
        'TOTAL KESELURUHAN PRODUK',
        bold: true,
        size: 10,
        align: xl.HorizontalAlign.Center,
        bg: subBgHex,
        bordered: true,
      );
      sheet.cell(idx(4, row))
        ..value = xl.IntCellValue(totalQty)
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
      sheet.cell(idx(5, row))
        ..value = xl.TextCellValue(_rupiah(totalOmzet))
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
      sheet.cell(idx(6, row))
        ..value = xl.TextCellValue(_rupiah(totalHpp))
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
      sheet.cell(idx(7, row))
        ..value = xl.TextCellValue(_rupiah(totalLaba))
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Right, bold: true, bg: subBgHex);
      row++;
    }

    row += 2;
    writeMerged(row, 0, 2, 'Mengetahui :', size: 10, align: xl.HorizontalAlign.Left);
    writeMerged(row, 5, 7, 'Langkat, $longDate', size: 10, align: xl.HorizontalAlign.Center);
    row += 4;
    writeMerged(row, 5, 7, '($ownerName)', bold: true, size: 10, align: xl.HorizontalAlign.Center);
    row++;
    writeMerged(row, 5, 7, 'Owner', size: 9, align: xl.HorizontalAlign.Center);

    final encoded = excel.encode();
    if (encoded == null) throw Exception('File Excel produk gagal dibuat.');
    return Uint8List.fromList(encoded);
  }

  static Future<void> exportExcel({
    required Map<String, dynamic> laporan,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final bytes = buildExcelBytes(
      laporan: laporan,
      labelPeriode: labelPeriode,
    );
    await _saveBytes(
      name: 'Laporan_Penjualan_Produk_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'xlsx',
      mime: MimeType.microsoftExcel,
    );
    await _catatAudit('Laporan Penjualan Produk (Excel)', labelPeriode);
  }
}
