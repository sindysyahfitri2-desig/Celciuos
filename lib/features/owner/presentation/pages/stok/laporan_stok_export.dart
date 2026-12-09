import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/data/owner_profile_store.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_control_helper.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class LaporanStokExport {
  LaporanStokExport._();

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

  static const _defaultAddress =
      'Jl. Arah Kampung Satu, Mekar Sawit, Kec. Sawit Seberang, Kab. Langkat, Sumatera Utara';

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

  static pw.Widget _pdfFallbackLogo() {
    return pw.Container(
      width: 54,
      height: 54,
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

  static pw.Widget _pdfKopSurat({
    required String storeName,
    required String address,
    required String contactLine,
    required Uint8List? logoBytes,
    required PdfColor navyPdf,
    required PdfColor mutedPdf,
  }) {
    pw.Widget logoWidget;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      try {
        final memImg = pw.MemoryImage(logoBytes);
        logoWidget = pw.ClipOval(
          child: pw.Container(
            width: 54,
            height: 54,
            child: pw.Image(memImg, fit: pw.BoxFit.cover),
          ),
        );
      } catch (_) {
        logoWidget = _pdfFallbackLogo();
      }
    } else {
      logoWidget = _pdfFallbackLogo();
    }

    return pw.Row(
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
                contactLine,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 8.5, color: mutedPdf),
              ),
            ],
          ),
        ),
        pw.SizedBox(width: 66),
      ],
    );
  }

  // ============================================================
  // EKSPOR PDF LAPORAN MANAJEMEN STOK RESMI (SERAGAM DENGAN LAPORAN TRANSAKSI)
  // ============================================================

  static Future<void> exportPdf({
    required Map<String, dynamic> laporan,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final longDate = '${now.day} ${_bulan[now.month - 1]} $y4';
    final docNo = 'LS-CC/$y4/$m2/$d2';

    final toko = (laporan['toko'] as Map?) ?? {};
    final storeName = (toko['nama_toko']?.toString().trim().isNotEmpty == true)
        ? toko['nama_toko'].toString().trim().toUpperCase()
        : kCelciousStoreName;
    final address = (toko['alamat']?.toString().trim().isNotEmpty == true)
        ? toko['alamat'].toString().trim()
        : _defaultAddress;
    final logoBytes = await CelciousReportExport.loadBrandLogoBytes();

    final ringkasan = (laporan['ringkasan'] as Map?) ?? {};
    final cepatHabis = (laporan['bahan_cepat_habis'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final terbuang = (laporan['bahan_terbuang'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final rekap = (laporan['rekap_bahan'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final ownerName = CelciousReportExport.resolveOwnerName(
      OwnerProfileStore.ownerName.value,
    );
    final customMaxMap = await StockControlHelper.loadCustomMaxStocks();

    // Evaluasi kontrol stok berbasis minimum & anti-menumpuk untuk setiap bahan baku
    final evaluatedMap = <String, StockControlEvaluation>{};
    final evaluations = <StockControlEvaluation>[];
    for (final raw in rekap) {
      final stokVal = _num(raw['stok_tersedia'] ?? raw['stok']);
      final nilaiVal = _num(raw['nilai_persediaan']);
      final hargaBeli = _num(raw['harga_beli']) > 0
          ? _num(raw['harga_beli'])
          : (stokVal > 0 ? nilaiVal / stokVal : 0.0);
      final normalized = <String, dynamic>{
        ...raw,
        'stok': stokVal,
        'harga_beli': hargaBeli,
      };
      final eval = StockControlHelper.evaluate(
        normalized,
        customMaxMap: customMaxMap,
      );
      evaluations.add(eval);
      evaluatedMap[eval.nama.toLowerCase()] = eval;
    }

    final perluRestock = evaluations.where((e) => e.perluRestock).toList()
      ..sort((a, b) {
        final cmp = a.level.index.compareTo(b.level.index);
        return cmp != 0 ? cmp : a.nama.compareTo(b.nama);
      });
    final overstockList = evaluations.where((e) => e.isOverstock).toList()
      ..sort((a, b) => b.modalBerlebih.compareTo(a.modalBerlebih));

    final countHabis =
        evaluations.where((e) => e.level == StockControlLevel.habis).length;
    final countMenipis =
        evaluations.where((e) => e.level == StockControlLevel.menipis).length;
    final countHampirMin = evaluations
        .where((e) => e.level == StockControlLevel.mendekatiMinimum)
        .length;
    final countBerlebih = overstockList.length;
    final countAman =
        evaluations.where((e) => e.level == StockControlLevel.aman).length;

    final totalEstBiayaRestock = perluRestock.fold<double>(
      0,
      (s, e) => s + e.estimasiBiayaRestock,
    );
    final totalModalBerlebih = overstockList.fold<double>(
      0,
      (s, e) => s + e.modalBerlebih,
    );

    // Filter pemakaian bahan baku yang benar-benar terpakai dari transaksi (> 0)
    final pemakaianAktif = cepatHabis
        .where((b) => _num(b['total_pemakaian']) > 0)
        .toList();

    // Urutkan rekap berdasarkan prioritas status: Habis -> Menipis -> Hampir Min -> Berlebih -> Aman
    int statusRank(StockControlLevel lvl) {
      switch (lvl) {
        case StockControlLevel.habis:
          return 0;
        case StockControlLevel.menipis:
          return 1;
        case StockControlLevel.mendekatiMinimum:
          return 2;
        case StockControlLevel.berlebih:
          return 3;
        case StockControlLevel.aman:
          return 4;
      }
    }

    final rekapSorted = List<Map>.from(rekap)
      ..sort((a, b) {
        final na = (a['nama_bahan_baku'] ?? '').toString().trim().toLowerCase();
        final nb = (b['nama_bahan_baku'] ?? '').toString().trim().toLowerCase();
        final ea = evaluatedMap[na];
        final eb = evaluatedMap[nb];
        final ra = ea != null ? statusRank(ea.level) : 4;
        final rb = eb != null ? statusRank(eb.level) : 4;
        if (ra != rb) return ra.compareTo(rb);
        return na.compareTo(nb);
      });

    final totalNilaiAsetRekap = rekapSorted.fold<double>(
      0,
      (s, b) => s + _num(b['nilai_persediaan']),
    );

    final navyPdf = PdfColor.fromInt(0xFF0B2540);
    final mutedPdf = PdfColor.fromInt(0xFF64788B);
    final borderPdf = PdfColor.fromInt(0xFFCBD5E1);
    final zebraBg = PdfColor.fromInt(0xFFF8FAFC);
    final softBg = PdfColor.fromInt(0xFFEEF5FB);
    final redPdf = PdfColor.fromInt(0xFFDC2626);
    final amberPdf = PdfColor.fromInt(0xFFD97706);
    final greenPdf = PdfColor.fromInt(0xFF0F9D75);
    final indigoPdf = PdfColor.fromInt(0xFF4F46E5);

    PdfColor colorForLevel(StockControlLevel lvl) {
      switch (lvl) {
        case StockControlLevel.habis:
          return redPdf;
        case StockControlLevel.menipis:
        case StockControlLevel.mendekatiMinimum:
          return amberPdf;
        case StockControlLevel.berlebih:
          return indigoPdf;
        case StockControlLevel.aman:
          return greenPdf;
      }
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
                  fontSize: 10.5,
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

    pw.Widget buildTable(
      List<String> headers,
      List<List<String>> rows, {
      Map<int, pw.Alignment>? alignments,
      Map<int, pw.TableColumnWidth>? columnWidths,
    }) {
      return pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        border: pw.TableBorder.all(color: borderPdf, width: 0.6),
        columnWidths: columnWidths,
        headerStyle: pw.TextStyle(
          fontSize: 7.8,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
        headerDecoration: pw.BoxDecoration(color: navyPdf),
        cellStyle: const pw.TextStyle(fontSize: 7.6),
        oddRowDecoration: pw.BoxDecoration(color: zebraBg),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4.5),
        cellAlignments: alignments ?? {},
      );
    }

    pw.Widget cellText(
      String text, {
      pw.TextAlign align = pw.TextAlign.left,
      bool bold = false,
      PdfColor? color,
      double size = 7.4,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4.5, vertical: 4),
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
          _pdfKopSurat(
            storeName: storeName,
            address: address,
            contactLine: kCelciousContact,
            logoBytes: logoBytes,
            navyPdf: navyPdf,
            mutedPdf: mutedPdf,
          ),
          pw.SizedBox(height: 8),
          pw.Divider(color: navyPdf, thickness: 1.5),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'LAPORAN MANAJEMEN & KONTROL STOK CELCIOUS COFFEE',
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

          // 1. RINGKASAN EKSEKUTIF (4 KARTU KPI + TABEL RINGKAS)
          sectionTitle(
            '1. RINGKASAN EKSEKUTIF PERSEDIAAN & KONTROL STOK',
            subtitle:
                'Ringkasan kondisi modal persediaan, kebutuhan restock berbasis minimum, dan potensi penumpukan stok.',
          ),
          pw.Row(
            children: [
              kpiBox(
                label: 'NILAI PERSEDIAAN',
                value: _rupiah(_num(ringkasan['total_nilai_persediaan'])),
                sub: '${evaluations.length} bahan aktif',
                accent: navyPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'EST. BELANJA RESTOCK',
                value: _rupiah(totalEstBiayaRestock),
                sub: '${perluRestock.length} bahan prioritas',
                accent: perluRestock.isEmpty ? greenPdf : amberPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'MODAL TERTAHAN (OVERSTOCK)',
                value: _rupiah(totalModalBerlebih),
                sub: '$countBerlebih bahan melebihi maks',
                accent: countBerlebih > 0 ? indigoPdf : greenPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'KERUGIAN WASTE',
                value: _rupiah(_num(ringkasan['total_kerugian_waste'])),
                sub: terbuang.isEmpty ? '0% waste' : '${terbuang.length} bahan',
                accent: _num(ringkasan['total_kerugian_waste']) > 0
                    ? redPdf
                    : greenPdf,
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          buildTable(
            ['Indikator Kinerja Operasional', 'Nilai'],
            [
              [
                'Total Porsi Produk Terjual (Transaksi Lunas)',
                '${_angka(_num(ringkasan['total_item_terjual']))} porsi',
              ],
              [
                'Estimasi Total HPP Pemakaian Bahan Resep',
                _rupiah(_num(ringkasan['total_estimasi_hpp'])),
              ],
              [
                'Total Biaya Pembelian (Restock) Periode Ini',
                _rupiah(_num(ringkasan['total_biaya_pembelian'])),
              ],
              [
                'Sebaran Status Kontrol Stok',
                '$countAman Aman  |  $countHampirMin Hampir Min  |  $countMenipis Menipis  |  $countHabis Habis  |  $countBerlebih Berlebih',
              ],
            ],
            alignments: {1: pw.Alignment.centerRight},
          ),

          // 2. DAFTAR BELANJA PRIORITAS (BERBASIS STOK MINIMUM)
          sectionTitle(
            '2. DAFTAR BELANJA PRIORITAS (BERBASIS STOK MINIMUM)',
            subtitle:
                'Pengadaan dipicu saat stok menyentuh/mendekati batas minimum (bukan belanja berkala) agar operasional aman tanpa menumpuk modal.',
          ),
          if (perluRestock.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFECFDF5),
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: greenPdf, width: 0.6),
              ),
              child: pw.Text(
                'Semua stok bahan baku masih berada di atas batas peringatan dini. Belum diperlukan belanja restock saat ini.',
                style: pw.TextStyle(
                  fontSize: 8,
                  color: greenPdf,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.4),
                2: pw.FlexColumnWidth(1.1),
                3: pw.FlexColumnWidth(1.0),
                4: pw.FlexColumnWidth(1.1),
                5: pw.FlexColumnWidth(1.3),
                6: pw.FlexColumnWidth(1.0),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Nama Bahan', bold: true, color: PdfColors.white),
                    cellText('Sisa Stok', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Batas Min', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Saran Beli', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Est. Biaya', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Status', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < perluRestock.length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i.isOdd ? zebraBg : PdfColors.white,
                    ),
                    children: [
                      cellText('${i + 1}', align: pw.TextAlign.center),
                      cellText(perluRestock[i].nama, bold: true),
                      cellText(
                        '${_angka(perluRestock[i].stok)} ${perluRestock[i].satuan}',
                        align: pw.TextAlign.right,
                      ),
                      cellText(
                        '${_angka(perluRestock[i].stokMinimum)} ${perluRestock[i].satuan}',
                        align: pw.TextAlign.right,
                      ),
                      cellText(
                        '+${_angka(perluRestock[i].saranJumlahRestock)} ${perluRestock[i].satuan}',
                        align: pw.TextAlign.right,
                        bold: true,
                        color: navyPdf,
                      ),
                      cellText(
                        _rupiah(perluRestock[i].estimasiBiayaRestock),
                        align: pw.TextAlign.right,
                      ),
                      cellText(
                        perluRestock[i].statusLabel.toUpperCase(),
                        align: pw.TextAlign.center,
                        bold: true,
                        color: colorForLevel(perluRestock[i].level),
                      ),
                    ],
                  ),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: softBg),
                  children: [
                    cellText('', align: pw.TextAlign.center),
                    cellText('TOTAL ESTIMASI BIAYA RESTOCK', bold: true, color: navyPdf),
                    cellText(''),
                    cellText(''),
                    cellText('${perluRestock.length} Bahan', align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText(_rupiah(totalEstBiayaRestock), align: pw.TextAlign.right, bold: true, color: navyPdf),
                    cellText('PRIORITAS', align: pw.TextAlign.center, bold: true, color: amberPdf),
                  ],
                ),
              ],
            ),

          // 3. KONTROL STOK BERLEBIH (OVERSTOCK / MODAL TERTANAM)
          if (overstockList.isNotEmpty) ...[
            sectionTitle(
              '3. KONTROL STOK BERLEBIH / OVERSTOCK (TUNDA RESTOCK)',
              subtitle:
                  'Bahan baku berikut melebihi batas maksimum (3x minimum). Tunda pembelian agar stok dapur tidak menumpuk dan modal tidak tertahan.',
            ),
            buildTable(
              ['No', 'Nama Bahan', 'Stok Saat Ini', 'Batas Maks', 'Kelebihan', 'Modal Tertahan'],
              [
                ...List.generate(overstockList.take(8).length, (i) {
                  final e = overstockList[i];
                  final lebih = e.stok - e.stokMaksimum;
                  return [
                    '${i + 1}',
                    e.nama,
                    '${_angka(e.stok)} ${e.satuan}',
                    '${_angka(e.stokMaksimum)} ${e.satuan}',
                    '+${_angka(lebih)} ${e.satuan}',
                    _rupiah(e.modalBerlebih),
                  ];
                }),
                [
                  '',
                  overstockList.length > 8
                      ? 'TOTAL (${overstockList.length} bahan overstock, ditampilkan 8 terbesar)'
                      : 'TOTAL MODAL TERTAHAN OVERSTOCK (${overstockList.length} bahan)',
                  '',
                  '',
                  '',
                  _rupiah(totalModalBerlebih),
                ],
              ],
              alignments: {
                0: pw.Alignment.center,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
              },
            ),
          ],

          // 4. PEMAKAIAN BAHAN BAKU DARI TRANSAKSI (HUBUNGAN STOK & PENJUALAN)
          sectionTitle(
            '4. PEMAKAIAN BAHAN BAKU DARI TRANSAKSI KASIR',
            subtitle:
                'Menampilkan bahan baku yang terpotong otomatis oleh transaksi penjualan lunas pada periode ini.',
          ),
          if (pemakaianAktif.isEmpty)
            pw.Text(
              'Belum ada pemakaian bahan baku dari transaksi lunas pada periode ini.',
              style: pw.TextStyle(fontSize: 8, color: mutedPdf),
            )
          else
            buildTable(
              ['Nama Bahan', 'Terpakai', 'Sisa Stok', 'Rata/Hari', 'Ketahanan Stok', 'Status'],
              pemakaianAktif.map((b) {
                final sat = b['satuan'] ?? '';
                final estNum = _num(b['estimasi_habis_hari']);
                final estText = b['estimasi_habis_hari'] == null
                    ? '-'
                    : (estNum > 90 ? '> 90 hari (Aman)' : '${_angka(estNum)} hari');
                final nama = (b['nama_bahan_baku'] ?? '-').toString();
                final eval = evaluatedMap[nama.trim().toLowerCase()];
                final statusTxt = eval != null
                    ? eval.statusLabel.toUpperCase()
                    : '${b['status_stok'] ?? 'aman'}'.toUpperCase();
                return [
                  nama,
                  '${_angka(_num(b['total_pemakaian']))} $sat',
                  '${_angka(_num(b['stok_tersedia']))} $sat',
                  '${_angka(_num(b['rata_pemakaian_harian']))} $sat',
                  estText,
                  statusTxt,
                ];
              }).toList(),
              alignments: {
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.center,
              },
            ),

          // 5. BAHAN TERBUANG / RUSAK / KEDALUWARSA (WASTE)
          sectionTitle(
            '5. BAHAN TERBUANG / RUSAK / KEDALUWARSA (WASTE)',
            subtitle:
                'Rekap pengurangan stok manual akibat bahan rusak, tumpah, atau kedaluwarsa.',
          ),
          if (terbuang.isEmpty)
            pw.Text(
              'Status Waste / Bahan Rusak: Tidak ada bahan baku terbuang atau rusak pada periode ini (0% waste).',
              style: pw.TextStyle(
                fontSize: 7.8,
                color: greenPdf,
                fontWeight: pw.FontWeight.bold,
              ),
            )
          else
            buildTable(
              ['Nama Bahan (Waste)', 'Alasan', 'Jumlah', 'Estimasi Kerugian', 'Catatan'],
              terbuang.map((w) {
                return [
                  '${w['nama_bahan_baku'] ?? '-'}',
                  '${w['alasan'] ?? '-'}'.toUpperCase(),
                  '${_angka(_num(w['total_jumlah']))} ${w['satuan'] ?? ''}',
                  _rupiah(_num(w['estimasi_kerugian'])),
                  '${w['catatan'] ?? '-'}',
                ];
              }).toList(),
              alignments: {
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
            ),

          // 6. REKAP LENGKAP PERSEDIAAN BAHAN BAKU (DIURUTKAN BERDASARKAN PRIORITAS)
          sectionTitle(
            '6. REKAP LENGKAP PERSEDIAAN BAHAN BAKU (URUTAN PRIORITAS STATUS)',
            subtitle:
                'Diurutkan dari bahan Habis, Menipis, Hampir Minimum, Berlebih (Overstock), hingga Aman agar mudah diaudit.',
          ),
          pw.Table(
            border: pw.TableBorder.all(color: borderPdf, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(20),
              1: pw.FlexColumnWidth(2.3),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1.1),
              4: pw.FlexColumnWidth(0.95),
              5: pw.FlexColumnWidth(0.95),
              6: pw.FlexColumnWidth(0.95),
              7: pw.FlexColumnWidth(1.15),
              8: pw.FlexColumnWidth(0.95),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navyPdf),
                children: [
                  cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Nama Bahan', bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Kategori', bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Stok', align: pw.TextAlign.right, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Min', align: pw.TextAlign.right, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Maks', align: pw.TextAlign.right, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Pakai', align: pw.TextAlign.right, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Nilai Aset', align: pw.TextAlign.right, bold: true, color: PdfColors.white, size: 7.2),
                  cellText('Status', align: pw.TextAlign.center, bold: true, color: PdfColors.white, size: 7.2),
                ],
              ),
              for (var i = 0; i < rekapSorted.length; i++)
                () {
                  final b = rekapSorted[i];
                  final sat = b['satuan'] ?? '';
                  final nama = (b['nama_bahan_baku'] ?? '-').toString();
                  final eval = evaluatedMap[nama.trim().toLowerCase()];
                  final level = eval?.level ?? StockControlLevel.aman;
                  final maxVal = eval?.stokMaksimum ?? (_num(b['stok_minimum']) * 3);
                  final statusLabel = eval != null
                      ? eval.statusLabel.toUpperCase()
                      : '${b['status_stok'] ?? 'aman'}'.toUpperCase();
                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i.isOdd ? zebraBg : PdfColors.white,
                    ),
                    children: [
                      cellText('${i + 1}', align: pw.TextAlign.center, size: 7.0),
                      cellText(nama, bold: level != StockControlLevel.aman, size: 7.0),
                      cellText('${b['kategori'] ?? '-'}', size: 6.9, color: mutedPdf),
                      cellText('${_angka(_num(b['stok_tersedia']))} $sat', align: pw.TextAlign.right, size: 7.0),
                      cellText('${_angka(_num(b['stok_minimum']))} $sat', align: pw.TextAlign.right, size: 7.0),
                      cellText('${_angka(maxVal)} $sat', align: pw.TextAlign.right, size: 7.0, color: mutedPdf),
                      cellText('${_angka(_num(b['total_pemakaian']))} $sat', align: pw.TextAlign.right, size: 7.0),
                      cellText(_rupiah(_num(b['nilai_persediaan'])), align: pw.TextAlign.right, size: 7.0),
                      cellText(
                        statusLabel,
                        align: pw.TextAlign.center,
                        bold: true,
                        color: colorForLevel(level),
                        size: 6.8,
                      ),
                    ],
                  );
                }(),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('', size: 7.2),
                  cellText('TOTAL NILAI PERSEDIAAN (${rekapSorted.length} BAHAN)', bold: true, color: navyPdf, size: 7.2),
                  cellText('', size: 7.2),
                  cellText('', size: 7.2),
                  cellText('', size: 7.2),
                  cellText('', size: 7.2),
                  cellText('', size: 7.2),
                  cellText(_rupiah(totalNilaiAsetRekap), align: pw.TextAlign.right, bold: true, color: navyPdf, size: 7.4),
                  cellText('', size: 7.2),
                ],
              ),
            ],
          ),

          // BLOK TANDA TANGAN SEIMBANG & RESMI
          pw.SizedBox(height: 26),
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
                  pw.SizedBox(height: 42),
                  pw.Text(
                    '(Admin / Pengelola Stok)',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 8.8,
                      fontWeight: pw.FontWeight.bold,
                      color: navyPdf,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Operasional Dapur',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 8, color: mutedPdf),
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
                  pw.SizedBox(height: 32),
                  pw.Text(
                    '($ownerName)',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 8.8,
                      fontWeight: pw.FontWeight.bold,
                      color: navyPdf,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Owner',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 8, color: mutedPdf),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    await _saveBytes(
      name: 'Laporan_Manajemen_Stok_${y4}_${m2}_$d2',
      bytes: bytes,
      ext: 'pdf',
      mime: MimeType.pdf,
    );
    await _catatAudit('Laporan Manajemen Stok (PDF)', labelPeriode);
  }

  // ============================================================
  // EKSPOR EXCEL 4-SHEET LAPORAN MANAJEMEN STOK
  // (KOP SURAT SERAGAM LAPORAN TRANSAKSI + FOOTER TANDA TANGAN OWNER)
  // ============================================================

  static Future<void> exportExcel({
    required Map<String, dynamic> laporan,
    required String labelPeriode,
  }) async {
    final now = DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final longDate = '${now.day} ${_bulan[now.month - 1]} $y4';

    final toko = (laporan['toko'] as Map?) ?? {};
    final storeName = (toko['nama_toko']?.toString().trim().isNotEmpty == true)
        ? toko['nama_toko'].toString().trim().toUpperCase()
        : kCelciousStoreName;
    final address = (toko['alamat']?.toString().trim().isNotEmpty == true)
        ? toko['alamat'].toString().trim()
        : _defaultAddress;
    final ownerName = CelciousReportExport.resolveOwnerName(
      OwnerProfileStore.ownerName.value,
    );

    final excel = xl.Excel.createExcel();
    excel.rename('Sheet1', 'Persediaan Bahan');

    final rekap = (laporan['rekap_bahan'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final cepatHabis = (laporan['bahan_cepat_habis'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final terbuang = (laporan['bahan_terbuang'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final thinBorder = xl.Border(
      borderStyle: xl.BorderStyle.Thin,
      borderColorHex: xl.ExcelColor.fromHexString('FF4A5D70'),
    );
    final headerDivider = xl.Border(
      borderStyle: xl.BorderStyle.Medium,
      borderColorHex: xl.ExcelColor.fromHexString('FF0B2540'),
    );
    final navyHex = xl.ExcelColor.fromHexString('FF0B2540');

    xl.CellIndex idx(int col, int row) =>
        xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row);

    void writeMerged(
      xl.Sheet sheet,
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

    xl.CellStyle headerCellStyle() => xl.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
      backgroundColorHex: navyHex,
      fontColorHex: xl.ExcelColor.white,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
    );

    xl.CellStyle dataCellStyle(xl.HorizontalAlign align) => xl.CellStyle(
      fontSize: 10,
      horizontalAlign: align,
      verticalAlign: xl.VerticalAlign.Center,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
    );

    int writeKopDanJudul(
      xl.Sheet sheet, {
      required int lastCol,
      required String reportTitle,
    }) {
      var row = 0;
      writeMerged(sheet, row++, 0, lastCol, storeName, bold: true, size: 15);
      writeMerged(sheet, row++, 0, lastCol, address, size: 10);
      writeMerged(
        sheet,
        row++,
        0,
        lastCol,
        kCelciousContact,
        size: 10,
        bottomBorder: headerDivider,
      );
      row++; // baris spasi

      writeMerged(sheet, row++, 0, lastCol, reportTitle, bold: true, size: 13);
      writeMerged(
        sheet,
        row++,
        0,
        lastCol,
        'Periode $labelPeriode',
        bold: true,
        size: 11,
      );
      row++; // baris spasi

      sheet.setRowHeight(0, 24);
      sheet.setRowHeight(1, 18);
      sheet.setRowHeight(2, 18);
      return row;
    }

    void writeOwnerSignatureFooter(
      xl.Sheet sheet, {
      required int startRow,
      required int lastCol,
    }) {
      var row = startRow + 2;
      final rightStart = lastCol >= 5 ? lastCol - 2 : (lastCol >= 3 ? lastCol - 1 : lastCol);

      writeMerged(
        sheet,
        row,
        0,
        1,
        'Mengetahui :',
        size: 10,
        align: xl.HorizontalAlign.Left,
      );
      writeMerged(
        sheet,
        row,
        rightStart,
        lastCol,
        'Langkat, $longDate',
        size: 10,
        align: xl.HorizontalAlign.Center,
      );
      row += 4;

      writeMerged(
        sheet,
        row,
        rightStart,
        lastCol,
        '($ownerName)',
        bold: true,
        size: 10,
        align: xl.HorizontalAlign.Center,
      );
      row++;

      writeMerged(
        sheet,
        row,
        rightStart,
        lastCol,
        'Owner',
        size: 10,
        align: xl.HorizontalAlign.Center,
      );
    }

    void writeStyledTable({
      required xl.Sheet sheet,
      required String reportTitle,
      required List<String> headers,
      required List<List<xl.CellValue>> rows,
      required List<xl.HorizontalAlign> aligns,
      required List<double> colWidths,
    }) {
      final lastCol = headers.length - 1;
      var row = writeKopDanJudul(
        sheet,
        lastCol: lastCol,
        reportTitle: reportTitle,
      );

      final hStyle = headerCellStyle();
      for (var c = 0; c < headers.length; c++) {
        sheet.cell(idx(c, row))
          ..value = xl.TextCellValue(headers[c])
          ..cellStyle = hStyle;
      }
      row++;

      if (rows.isEmpty) {
        writeMerged(
          sheet,
          row++,
          0,
          lastCol,
          'Belum ada data pada periode ini.',
          size: 10,
          bordered: true,
        );
      } else {
        for (final r in rows) {
          for (var c = 0; c < headers.length; c++) {
            sheet.cell(idx(c, row))
              ..value = r[c]
              ..cellStyle = dataCellStyle(aligns[c]);
          }
          row++;
        }
      }

      writeOwnerSignatureFooter(sheet, startRow: row, lastCol: lastCol);

      for (var c = 0; c < colWidths.length; c++) {
        sheet.setColumnWidth(c, colWidths[c]);
      }
    }

    // Sheet 1: Persediaan Bahan
    writeStyledTable(
      sheet: excel['Persediaan Bahan'],
      reportTitle: 'LAPORAN PERSEDIAAN BAHAN BAKU CELCIOUS COFFEE',
      headers: const [
        'No',
        'Nama Bahan',
        'Kategori',
        'Stok Tersedia',
        'Stok Minimum',
        'Satuan',
        'Status',
        'Harga Beli',
        'Nilai Aset',
        'Masuk',
        'Keluar / Waste',
        'Pemakaian Kasir',
      ],
      rows: List.generate(rekap.length, (i) {
        final b = rekap[i];
        return [
          xl.IntCellValue(i + 1),
          xl.TextCellValue('${b['nama_bahan_baku'] ?? '-'}'),
          xl.TextCellValue('${b['kategori'] ?? '-'}'),
          xl.DoubleCellValue(_num(b['stok_tersedia'])),
          xl.DoubleCellValue(_num(b['stok_minimum'])),
          xl.TextCellValue('${b['satuan'] ?? ''}'),
          xl.TextCellValue('${b['status_stok'] ?? 'aman'}'.toUpperCase()),
          xl.TextCellValue(_rupiah(_num(b['harga_beli']))),
          xl.TextCellValue(_rupiah(_num(b['nilai_persediaan']))),
          xl.DoubleCellValue(_num(b['total_masuk'])),
          xl.DoubleCellValue(_num(b['total_keluar'])),
          xl.DoubleCellValue(_num(b['total_pemakaian'])),
        ];
      }),
      aligns: const [
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Left,
        xl.HorizontalAlign.Left,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
      ],
      colWidths: const [7, 24, 16, 14, 14, 10, 12, 18, 20, 11, 14, 16],
    );

    // Sheet 2: Bahan Cepat Habis (khusus pemakaian bahan baku)
    writeStyledTable(
      sheet: excel['Bahan Cepat Habis'],
      reportTitle: 'LAPORAN BAHAN BAKU CEPAT HABIS CELCIOUS COFFEE',
      headers: const [
        'No',
        'Nama Bahan',
        'Satuan',
        'Pemakaian Penjualan',
        'Sisa Stok',
        'Rata-rata/Hari',
        'Estimasi Habis (Hari)',
        'Status',
      ],
      rows: List.generate(cepatHabis.length, (i) {
        final b = cepatHabis[i];
        return [
          xl.IntCellValue(i + 1),
          xl.TextCellValue('${b['nama_bahan_baku'] ?? '-'}'),
          xl.TextCellValue('${b['satuan'] ?? ''}'),
          xl.DoubleCellValue(_num(b['total_pemakaian'])),
          xl.DoubleCellValue(_num(b['stok_tersedia'])),
          xl.DoubleCellValue(_num(b['rata_pemakaian_harian'])),
          xl.TextCellValue(
            b['estimasi_habis_hari'] == null ? '-' : '${b['estimasi_habis_hari']} hari',
          ),
          xl.TextCellValue('${b['status_stok'] ?? 'aman'}'.toUpperCase()),
        ];
      }),
      aligns: const [
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Left,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Center,
      ],
      colWidths: const [7, 24, 12, 20, 14, 16, 20, 14],
    );

    // Sheet 4: Bahan Terbuang (Waste)
    writeStyledTable(
      sheet: excel['Bahan Terbuang (Waste)'],
      reportTitle: 'LAPORAN BAHAN TERBUANG (WASTE) CELCIOUS COFFEE',
      headers: const [
        'No',
        'Nama Bahan',
        'Alasan',
        'Jumlah Terbuang',
        'Satuan',
        'Estimasi Kerugian',
        'Catatan',
      ],
      rows: List.generate(terbuang.length, (i) {
        final w = terbuang[i];
        return [
          xl.IntCellValue(i + 1),
          xl.TextCellValue('${w['nama_bahan_baku'] ?? '-'}'),
          xl.TextCellValue('${w['alasan'] ?? '-'}'.toUpperCase()),
          xl.DoubleCellValue(_num(w['total_jumlah'])),
          xl.TextCellValue('${w['satuan'] ?? ''}'),
          xl.TextCellValue(_rupiah(_num(w['estimasi_kerugian']))),
          xl.TextCellValue('${w['catatan'] ?? '-'}'),
        ];
      }),
      aligns: const [
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Left,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Left,
      ],
      colWidths: const [7, 24, 16, 16, 12, 20, 28],
    );

    final bytes = excel.encode();
    if (bytes == null) throw Exception('File Excel gagal dibuat.');
    await _saveBytes(
      name: 'Laporan_Manajemen_Stok_${y4}_${m2}_$d2',
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mime: MimeType.microsoftExcel,
    );
    await _catatAudit('Laporan Manajemen Stok (Excel)', labelPeriode);
  }
}
