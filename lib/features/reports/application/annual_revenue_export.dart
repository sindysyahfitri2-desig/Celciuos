import 'dart:math' as math;
import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/data/owner_profile_store.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_control_helper.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_management_service.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_metode_bayar_export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Data rekap satu bulan untuk Grafik & Laporan Tahunan + Pendapatan.
class MonthlyRevenueSummary {
  const MonthlyRevenueSummary({
    required this.month,
    required this.transactionCount,
    required this.revenue,
    required this.cashRevenue,
    required this.nonCashRevenue,
    required this.expense,
    required this.tax,
  });

  final int month; // 1..12
  final int transactionCount;
  final double revenue;
  final double cashRevenue;
  final double nonCashRevenue;
  final double expense;
  final double tax;

  double get netIncome => revenue - expense;
}

/// Snapshot komprehensif Laporan Tahunan:
/// merangkum Transaksi & Pendapatan, Kas Laci, Penjualan Produk,
/// Manajemen Stok & Waste, Pengeluaran, serta Metode Pembayaran.
class AnnualRevenueSnapshot {
  const AnnualRevenueSnapshot({
    required this.year,
    required this.months,
    this.kasModalAwal = 0,
    this.kasPemasukanLain = 0,
    this.kasSaatIni = 0,
    this.kasMutasiRows = const [],
    this.kasKeluarRows = const [],
    this.restockExpenseRows = const [],
    this.paymentMethods = const [],
    this.totalPorsiProduk = 0,
    this.totalOmzetProduk = 0,
    this.totalHppProduk = 0,
    this.topProducts = const [],
    this.slowProducts = const [],
    this.totalNilaiPersediaan = 0,
    this.totalBiayaRestock = 0,
    this.totalKerugianWaste = 0,
    this.totalBahanAktif = 0,
    this.totalBahanPerluRestock = 0,
    this.totalBahanOverstock = 0,
    this.modalTertahanOverstock = 0,
    this.topUsedIngredients = const [],
    this.priorityRestockIngredients = const [],
    this.wasteItems = const [],
  });

  final int year;
  final List<MonthlyRevenueSummary> months;

  // Kas Laci Tahunan
  final double kasModalAwal;
  final double kasPemasukanLain;
  final double kasSaatIni;
  final List<Map<String, dynamic>> kasMutasiRows;

  // Rangkuman Pengeluaran & Metode Pembayaran Tahunan
  final List<Map<String, dynamic>> kasKeluarRows;
  final List<Map<String, dynamic>> restockExpenseRows;
  final List<PaymentMethodSummaryRow> paymentMethods;

  // Rangkuman Produk Tahunan
  final double totalPorsiProduk;
  final double totalOmzetProduk;
  final double totalHppProduk;
  final List<Map<String, dynamic>> topProducts;
  final List<Map<String, dynamic>> slowProducts;

  // Rangkuman Stok & Waste Tahunan
  final double totalNilaiPersediaan;
  final double totalBiayaRestock;
  final double totalKerugianWaste;
  final int totalBahanAktif;
  final int totalBahanPerluRestock;
  final int totalBahanOverstock;
  final double modalTertahanOverstock;
  final List<Map<String, dynamic>> topUsedIngredients;
  final List<StockControlEvaluation> priorityRestockIngredients;
  final List<Map<String, dynamic>> wasteItems;

  static double _parseNum(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  int get totalTransactions =>
      months.fold<int>(0, (s, m) => s + m.transactionCount);
  double get totalRevenue => months.fold<double>(0, (s, m) => s + m.revenue);
  double get totalCash => months.fold<double>(0, (s, m) => s + m.cashRevenue);
  double get totalNonCash =>
      months.fold<double>(0, (s, m) => s + m.nonCashRevenue);
  double get totalExpense => months.fold<double>(0, (s, m) => s + m.expense);
  double get totalPengeluaranRestock => restockExpenseRows.isNotEmpty
      ? restockExpenseRows.fold<double>(
          0,
          (s, r) => s + _parseNum(r['total_harga'] ?? r['harga_beli']),
        )
      : totalBiayaRestock;
  double get totalPengeluaranGabungan => totalExpense + totalPengeluaranRestock;
  double get totalTax => months.fold<double>(0, (s, m) => s + m.tax);
  double get totalNetIncome => totalRevenue - totalExpense;
  double get totalLabaProduk => totalOmzetProduk - totalHppProduk;
  double get kasSaldoBersih => kasSaatIni > 0
      ? kasSaatIni
      : (kasModalAwal + totalCash + kasPemasukanLain - totalExpense);
}

/// Service ringan untuk mengambil & mengagregasi data Pendapatan Tahunan / Bulanan dari API.
class AnnualRevenueService {
  AnnualRevenueService._();

  static const _bulanSingkat = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const _bulanPenuh = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static String shortMonth(int m) =>
      (m >= 1 && m <= 12) ? _bulanSingkat[m - 1] : '-';

  static String fullMonth(int m) =>
      (m >= 1 && m <= 12) ? _bulanPenuh[m - 1] : '-';

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0.0;
  }

  static Future<AnnualRevenueSnapshot> fetchYear(int year) async {
    final query = <String, String>{
      'dari_tanggal': '$year-01-01',
      'sampai_tanggal': '$year-12-31',
    };

    final res = await Future.wait([
      ApiService.get('laporan', query: {...query, 'status_bayar': 'lunas'})
          .catchError((_) => <String, dynamic>{}),
      ApiService.get('laporan/kas-laci', query: query)
          .catchError((_) => <String, dynamic>{}),
      ApiService.get('stok/laporan', query: query)
          .catchError((_) => <String, dynamic>{}),
      StockControlHelper.loadCustomMaxStocks(),
      StockManagementService.getRiwayatStok(
        jenis: 'masuk',
        dariTanggal: '$year-01-01',
        sampaiTanggal: '$year-12-31',
        limit: 500,
      ).catchError((_) => <Map<String, dynamic>>[]),
    ]);

    final trxCount = List<int>.filled(12, 0);
    final rev = List<double>.filled(12, 0);
    final cash = List<double>.filled(12, 0);
    final nonCash = List<double>.filled(12, 0);
    final tax = List<double>.filled(12, 0);
    final exp = List<double>.filled(12, 0);

    final lapRes = res[0] as Map<String, dynamic>;
    final lapData = lapRes['data'] is Map
        ? Map<String, dynamic>.from(lapRes['data'] as Map)
        : <String, dynamic>{};
    final trxRaw = (lapData['transaksi'] as List? ?? const []).whereType<Map>();

    for (final t in trxRaw) {
      final status = (t['status_bayar'] ?? '').toString().toLowerCase();
      if (status.isNotEmpty && status != 'lunas') continue;
      final rawDate = (t['dibayar_pada'] ?? t['tanggal'])?.toString() ?? '';
      final dt = DateTime.tryParse(rawDate)?.toLocal();
      if (dt == null || dt.year != year) continue;
      final idx = dt.month - 1;
      if (idx < 0 || idx >= 12) continue;

      final total = _num(t['total']);
      final ppn = _num(t['ppn'] ?? t['nominal_ppn']);
      final metode = ((t['metode_pembayaran'] is Map
                  ? t['metode_pembayaran']['nama_metode']
                  : null) ??
              (t['midtrans_order_id'] != null ? 'QRIS' : 'Cash'))
          .toString()
          .toLowerCase();
      final isCash = metode.contains('cash') || metode.contains('tunai');

      trxCount[idx]++;
      rev[idx] += total;
      tax[idx] += ppn;
      if (isCash) {
        cash[idx] += total;
      } else {
        nonCash[idx] += total;
      }
    }

    final kasRes = res[1] as Map<String, dynamic>;
    final kasData = kasRes['data'] is Map
        ? Map<String, dynamic>.from(kasRes['data'] as Map)
        : <String, dynamic>{};
    final kasRingkasan = kasData['ringkasan'] is Map
        ? Map<String, dynamic>.from(kasData['ringkasan'] as Map)
        : <String, dynamic>{};
    final kasRows = (kasData['baris'] as List? ?? const []).whereType<Map>();
    double kasModalAwalFromRingkasan = _num(kasRingkasan['kas_awal']);
    double kasSaatIniFromRingkasan = _num(kasRingkasan['kas_saat_ini']);
    double kasModalAwalRows = 0;
    double kasPemasukanLain = 0;
    final kasMutasiRows = <Map<String, dynamic>>[];

    for (final b in kasRows) {
      final jenis = (b['jenis'] ?? '').toString().toLowerCase();
      final ket = (b['keterangan'] ?? '').toString().trim();
      final ketLower = ket.toLowerCase();
      final nominal = _num(b['jumlah'] ?? b['nominal']);
      if (jenis == 'keluar') {
        final rawDate =
            (b['waktu'] ?? b['tanggal'] ?? b['created_at'])?.toString() ?? '';
        final dt = DateTime.tryParse(rawDate)?.toLocal();
        if (dt != null && dt.year == year) {
          final idx = dt.month - 1;
          if (idx >= 0 && idx < 12) exp[idx] += nominal;
        }
        kasMutasiRows.add(Map<String, dynamic>.from(b));
      } else if (jenis == 'masuk') {
        if (ketLower == 'kas awal shift' || ketLower == 'kas awal') {
          kasModalAwalRows += nominal;
        } else if (ketLower != 'penjualan cash') {
          kasPemasukanLain += nominal;
          kasMutasiRows.add(Map<String, dynamic>.from(b));
        }
      }
    }
    final kasModalAwal = kasModalAwalFromRingkasan > 0
        ? kasModalAwalFromRingkasan
        : kasModalAwalRows;

    // Rangkuman Produk & Stok Tahunan dari stok/laporan
    final stokRes = res[2] as Map<String, dynamic>;
    final customMaxMap = res[3] as Map<int, double>;
    final stokData = stokRes['data'] is Map
        ? Map<String, dynamic>.from(stokRes['data'] as Map)
        : <String, dynamic>{};
    final stokRingkasan = stokData['ringkasan'] is Map
        ? Map<String, dynamic>.from(stokData['ringkasan'] as Map)
        : <String, dynamic>{};

    final topProducts = (stokData['produk_terlaris'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final slowProducts = (stokData['produk_kurang_laku'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final totalPorsiProduk = topProducts.fold<double>(
      0,
      (s, p) => s + _num(p['total_terjual']),
    );
    final totalOmzetProduk = topProducts.fold<double>(
      0,
      (s, p) => s + _num(p['total_omzet']),
    );
    final totalHppProduk = topProducts.fold<double>(
      0,
      (s, p) => s + _num(p['estimasi_hpp']),
    );

    final rekapBahan = (stokData['rekap_bahan'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final evaluations = <StockControlEvaluation>[];
    for (final raw in rekapBahan) {
      final stokVal = _num(raw['stok_tersedia'] ?? raw['stok']);
      final nilaiVal = _num(raw['nilai_persediaan']);
      final hargaBeli = _num(raw['harga_beli']) > 0
          ? _num(raw['harga_beli'])
          : (stokVal > 0 ? nilaiVal / stokVal : 0.0);
      evaluations.add(
        StockControlHelper.evaluate(
          {...raw, 'stok': stokVal, 'harga_beli': hargaBeli},
          customMaxMap: customMaxMap,
        ),
      );
    }

    final perluRestock = evaluations.where((e) => e.perluRestock).toList()
      ..sort((a, b) => a.level.index.compareTo(b.level.index));
    final overstock = evaluations.where((e) => e.isOverstock).toList();
    final modalTertahanOverstock = overstock.fold<double>(
      0,
      (s, e) => s + e.modalBerlebih,
    );
    final topUsedIngredients = (stokData['bahan_cepat_habis'] as List? ?? const [])
        .whereType<Map>()
        .where((b) => _num(b['total_pemakaian']) > 0)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final wasteItems = (stokData['bahan_terbuang'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final kasKeluarRows = kasMutasiRows
        .where((b) => (b['jenis'] ?? '').toString().toLowerCase() == 'keluar')
        .toList();
    final restockExpenseRows = (res[4] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => _num(e['total_harga'] ?? e['harga_beli']) > 0)
        .toList();
    final paymentMethods =
        LaporanMetodeBayarExport.aggregateFromLaporanData(lapData);

    return AnnualRevenueSnapshot(
      year: year,
      months: [
        for (var i = 0; i < 12; i++)
          MonthlyRevenueSummary(
            month: i + 1,
            transactionCount: trxCount[i],
            revenue: rev[i],
            cashRevenue: cash[i],
            nonCashRevenue: nonCash[i],
            expense: exp[i],
            tax: tax[i],
          ),
      ],
      kasModalAwal: kasModalAwal,
      kasPemasukanLain: kasPemasukanLain,
      kasSaatIni: kasSaatIniFromRingkasan,
      kasMutasiRows: kasMutasiRows,
      kasKeluarRows: kasKeluarRows,
      restockExpenseRows: restockExpenseRows,
      paymentMethods: paymentMethods,
      totalPorsiProduk: totalPorsiProduk > 0
          ? totalPorsiProduk
          : _num(stokRingkasan['total_item_terjual']),
      totalOmzetProduk: totalOmzetProduk,
      totalHppProduk: totalHppProduk > 0
          ? totalHppProduk
          : _num(stokRingkasan['total_estimasi_hpp']),
      topProducts: topProducts,
      slowProducts: slowProducts,
      totalNilaiPersediaan: _num(stokRingkasan['total_nilai_persediaan']),
      totalBiayaRestock: _num(stokRingkasan['total_biaya_pembelian']),
      totalKerugianWaste: _num(stokRingkasan['total_kerugian_waste']),
      totalBahanAktif: evaluations.isNotEmpty
          ? evaluations.length
          : (_num(stokRingkasan['total_bahan_baku']).round()),
      totalBahanPerluRestock: perluRestock.length,
      totalBahanOverstock: overstock.length,
      modalTertahanOverstock: modalTertahanOverstock,
      topUsedIngredients: topUsedIngredients,
      priorityRestockIngredients: perluRestock,
      wasteItems: wasteItems,
    );
  }
}

/// Ekspor PDF & Excel resmi untuk Laporan Tahunan & Pendapatan (Jan–Des).
class AnnualRevenueExport {
  AnnualRevenueExport._();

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

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  static String _rupiah(num value) =>
      CelciousReportExport.formatRupiah(value);

  static String _shortRp(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}jt';
    if (v >= 1000) return '${(v / 1000).round()}rb';
    return v.round().toString();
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

  static Future<Uint8List> buildPdfBytes(
    AnnualRevenueSnapshot snap, {
    Uint8List? logoBytes,
    String? ownerNameOverride,
    DateTime? printedAt,
  }) async {
    final now = printedAt ?? DateTime.now();
    final d2 = now.day.toString().padLeft(2, '0');
    final m2 = now.month.toString().padLeft(2, '0');
    final y4 = now.year.toString();
    final longDate = '${now.day} ${_bulan[now.month - 1]} $y4';
    final docNo = 'LT-CC/$y4/$m2/$d2';

    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final navyPdf = PdfColor.fromInt(0xFF0B2540);
    final bluePdf = PdfColor.fromInt(0xFF0B6285);
    final greenPdf = PdfColor.fromInt(0xFF0F9D75);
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

    final maxChartVal = snap.months.fold<double>(
      0,
      (m, item) => math.max(m, math.max(item.revenue, item.expense)),
    );
    final safeMax = maxChartVal > 0 ? maxChartVal : 1.0;
    const chartMaxBarHeight = 96.0;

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
          // Kop Surat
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
                  'LAPORAN TAHUNAN & PENDAPATAN CELCIOUS COFFEE',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 11.8,
                    fontWeight: pw.FontWeight.bold,
                    color: navyPdf,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Periode Tahun ${snap.year}  |  Dicetak: $longDate',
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
            '1. RINGKASAN KINERJA PENDAPATAN TAHUN ${snap.year}',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            children: [
              kpiBox(
                label: 'PENDAPATAN (OMZET)',
                value: _rupiah(snap.totalRevenue),
                sub: 'Tunai ${_rupiah(snap.totalCash)} | QR ${_rupiah(snap.totalNonCash)}',
                accent: navyPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'PENGELUARAN KAS',
                value: _rupiah(snap.totalExpense),
                sub: 'Mutasi keluar kas laci',
                accent: redPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'PENDAPATAN BERSIH',
                value: _rupiah(snap.totalNetIncome),
                sub: 'Omzet dikurangi pengeluaran',
                accent: snap.totalNetIncome >= 0 ? greenPdf : redPdf,
              ),
              pw.SizedBox(width: 7),
              kpiBox(
                label: 'TOTAL TRANSAKSI',
                value: '${snap.totalTransactions} Trx',
                sub: 'Rata-rata ${(snap.totalTransactions / 12).toStringAsFixed(1)} trx/bln',
                accent: bluePdf,
              ),
            ],
          ),

          // 2. Grafik Batang 12 Bulan
          pw.SizedBox(height: 14),
          pw.Text(
            '2. GRAFIK PENDAPATAN VS PENGELUARAN PER BULAN (JAN - DES ${snap.year})',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 8),
            decoration: pw.BoxDecoration(
              color: zebraBg,
              borderRadius: pw.BorderRadius.circular(5),
              border: pw.Border.all(color: borderPdf, width: 0.7),
            ),
            child: pw.Column(
              children: [
                pw.Row(
                  children: [
                    pw.Container(width: 8, height: 8, color: navyPdf),
                    pw.SizedBox(width: 4),
                    pw.Text(
                      'Pendapatan (Omzet)',
                      style: pw.TextStyle(fontSize: 7.4, color: mutedPdf),
                    ),
                    pw.SizedBox(width: 14),
                    pw.Container(width: 8, height: 8, color: redPdf),
                    pw.SizedBox(width: 4),
                    pw.Text(
                      'Pengeluaran Kas',
                      style: pw.TextStyle(fontSize: 7.4, color: mutedPdf),
                    ),
                    pw.Spacer(),
                    pw.Text(
                      'Skala maks: ${_shortRp(maxChartVal)}',
                      style: pw.TextStyle(fontSize: 7.2, color: mutedPdf),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.SizedBox(
                  height: chartMaxBarHeight + 16,
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      for (final m in snap.months)
                        pw.Expanded(
                          child: pw.Column(
                            mainAxisAlignment: pw.MainAxisAlignment.end,
                            children: [
                              pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.center,
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Container(
                                    width: 11,
                                    height: m.revenue > 0
                                        ? math.max(
                                            3.0,
                                            (m.revenue / safeMax) *
                                                chartMaxBarHeight,
                                          )
                                        : 1.5,
                                    color: navyPdf,
                                  ),
                                  if (m.expense > 0) ...[
                                    pw.SizedBox(width: 2),
                                    pw.Container(
                                      width: 6,
                                      height: math.max(
                                        3.0,
                                        (m.expense / safeMax) *
                                            chartMaxBarHeight,
                                      ),
                                      color: redPdf,
                                    ),
                                  ],
                                ],
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                AnnualRevenueService.shortMonth(m.month),
                                style: pw.TextStyle(
                                  fontSize: 7.2,
                                  color: mutedPdf,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Tabel Rekap Bulanan
          pw.SizedBox(height: 14),
          pw.Text(
            '3. TABEL REKAP PENDAPATAN BULANAN (${snap.year})',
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
              0: pw.FlexColumnWidth(1.3),
              1: pw.FixedColumnWidth(54),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1.2),
              4: pw.FlexColumnWidth(1.3),
              5: pw.FlexColumnWidth(1.2),
              6: pw.FlexColumnWidth(1.3),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navyPdf),
                children: [
                  cellText('Bulan', bold: true, color: PdfColors.white),
                  cellText('Trx', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                  cellText('Tunai', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  cellText('Non-Tunai', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  cellText('Omzet', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  cellText('Pengeluaran', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  cellText('Bersih', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                ],
              ),
              for (final m in snap.months)
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: m.month.isEven ? zebraBg : PdfColors.white,
                  ),
                  children: [
                    cellText(AnnualRevenueService.fullMonth(m.month), bold: true),
                    cellText('${m.transactionCount}', align: pw.TextAlign.center),
                    cellText(_rupiah(m.cashRevenue), align: pw.TextAlign.right),
                    cellText(_rupiah(m.nonCashRevenue), align: pw.TextAlign.right),
                    cellText(_rupiah(m.revenue), align: pw.TextAlign.right, bold: true),
                    cellText(_rupiah(m.expense), align: pw.TextAlign.right, color: m.expense > 0 ? redPdf : mutedPdf),
                    cellText(
                      _rupiah(m.netIncome),
                      align: pw.TextAlign.right,
                      bold: true,
                      color: m.netIncome >= 0 ? greenPdf : redPdf,
                    ),
                  ],
                ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('TOTAL ${snap.year}', bold: true, color: navyPdf),
                  cellText('${snap.totalTransactions} Trx', align: pw.TextAlign.center, bold: true, color: navyPdf),
                  cellText(_rupiah(snap.totalCash), align: pw.TextAlign.right, bold: true, color: navyPdf),
                  cellText(_rupiah(snap.totalNonCash), align: pw.TextAlign.right, bold: true, color: navyPdf),
                  cellText(_rupiah(snap.totalRevenue), align: pw.TextAlign.right, bold: true, color: navyPdf),
                  cellText(_rupiah(snap.totalExpense), align: pw.TextAlign.right, bold: true, color: redPdf),
                  cellText(
                    _rupiah(snap.totalNetIncome),
                    align: pw.TextAlign.right,
                    bold: true,
                    color: snap.totalNetIncome >= 0 ? greenPdf : redPdf,
                  ),
                ],
              ),
            ],
          ),

          // 4. Rangkuman Penjualan & Analisis Produk Tahunan
          pw.SizedBox(height: 14),
          pw.Text(
            '4. RANGKUMAN PENJUALAN PRODUK TAHUN ${snap.year}',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            'Total Porsi Terjual: ${snap.totalPorsiProduk.round()} porsi  |  '
            'Omzet Produk: ${_rupiah(snap.totalOmzetProduk)}  |  '
            'Est. HPP Resep: ${_rupiah(snap.totalHppProduk)}  |  '
            'Est. Laba Produk: ${_rupiah(snap.totalLabaProduk)}',
            style: pw.TextStyle(fontSize: 7.8, color: navyPdf, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 5),
          if (snap.topProducts.isEmpty)
            pw.Text(
              'Belum ada penjualan produk tercatat pada tahun ${snap.year}.',
              style: pw.TextStyle(fontSize: 7.8, color: mutedPdf),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.4),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FixedColumnWidth(46),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Produk Terlaris', bold: true, color: PdfColors.white),
                    cellText('Kategori', bold: true, color: PdfColors.white),
                    cellText('Terjual', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Omzet', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Est. Laba', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < snap.topProducts.take(10).length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: i.isOdd ? zebraBg : PdfColors.white),
                    children: [
                      cellText('${i + 1}', align: pw.TextAlign.center),
                      cellText('${snap.topProducts[i]['nama_produk'] ?? '-'}', bold: true),
                      cellText('${snap.topProducts[i]['kategori'] ?? '-'}', color: mutedPdf),
                      cellText('${_num(snap.topProducts[i]['total_terjual']).round()}x', align: pw.TextAlign.right, bold: true),
                      cellText(_rupiah(_num(snap.topProducts[i]['total_omzet'])), align: pw.TextAlign.right),
                      cellText(_rupiah(_num(snap.topProducts[i]['estimasi_laba'])), align: pw.TextAlign.right, bold: true, color: greenPdf),
                    ],
                  ),
              ],
            ),

          // 5. Rangkuman Manajemen Stok, Kas Laci & Waste Tahunan
          pw.SizedBox(height: 14),
          pw.Text(
            '5. RANGKUMAN KAS LACI, MANAJEMEN STOK & WASTE TAHUN ${snap.year}',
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
              1: pw.FlexColumnWidth(1.4),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navyPdf),
                children: [
                  cellText('Indikator Kas Laci & Persediaan Stok', bold: true, color: PdfColors.white),
                  cellText('Nilai / Kondisi', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Modal Awal Laci Shift Tercatat'),
                  cellText(_rupiah(snap.kasModalAwal), align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Penjualan Tunai (Cash) Masuk ke Laci'),
                  cellText(_rupiah(snap.totalCash), align: pw.TextAlign.right, bold: true, color: greenPdf),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Pemasukan Kas Laci Lainnya (Non-Penjualan)'),
                  cellText(_rupiah(snap.kasPemasukanLain), align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Total Pengeluaran dari Kas Laci'),
                  cellText(
                    '-${_rupiah(snap.totalExpense)}',
                    align: pw.TextAlign.right,
                    bold: true,
                    color: snap.totalExpense > 0 ? redPdf : mutedPdf,
                  ),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('Saldo Kas Laci Akhir / Saat Ini', bold: true, color: navyPdf),
                  cellText(_rupiah(snap.kasSaldoBersih), align: pw.TextAlign.right, bold: true, color: navyPdf),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Total Nilai Aset Persediaan Bahan Baku (${snap.totalBahanAktif} bahan aktif)'),
                  cellText(_rupiah(snap.totalNilaiPersediaan), align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Total Biaya Pembelian / Restock Tahun ${snap.year}'),
                  cellText(_rupiah(snap.totalBiayaRestock), align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Total Kerugian Bahan Terbuang / Rusak (Waste)'),
                  cellText(
                    _rupiah(snap.totalKerugianWaste),
                    align: pw.TextAlign.right,
                    bold: true,
                    color: snap.totalKerugianWaste > 0 ? redPdf : greenPdf,
                  ),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Status Kontrol Stok Saat Ini (Perlu Restock / Overstock)'),
                  cellText(
                    '${snap.totalBahanPerluRestock} Perlu Restock  |  ${snap.totalBahanOverstock} Overstock (${_rupiah(snap.modalTertahanOverstock)})',
                    align: pw.TextAlign.right,
                    bold: true,
                    color: snap.totalBahanPerluRestock > 0 ? redPdf : greenPdf,
                  ),
                ],
              ),
            ],
          ),

          // 6. Rangkuman Pengeluaran Tahunan (Kas Keluar & Belanja Stok)
          pw.SizedBox(height: 14),
          pw.Text(
            '6. RANGKUMAN PENGELUARAN TAHUNAN (KAS KELUAR & BELANJA STOK)',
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
              1: pw.FlexColumnWidth(1.4),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navyPdf),
                children: [
                  cellText('Komponen Pengeluaran Tahun ${snap.year}', bold: true, color: PdfColors.white),
                  cellText('Nominal', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                ],
              ),
              pw.TableRow(
                children: [
                  cellText('Pengeluaran Kas Laci Operasional (${snap.kasKeluarRows.length} catatan)'),
                  cellText(_rupiah(snap.totalExpense), align: pw.TextAlign.right, bold: true, color: redPdf),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: zebraBg),
                children: [
                  cellText('Belanja / Restock Bahan Baku (${snap.restockExpenseRows.length} catatan)'),
                  cellText(_rupiah(snap.totalPengeluaranRestock), align: pw.TextAlign.right, bold: true),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: softBg),
                children: [
                  cellText('TOTAL PENGELUARAN GABUNGAN TAHUN ${snap.year}', bold: true, color: navyPdf),
                  cellText(_rupiah(snap.totalPengeluaranGabungan), align: pw.TextAlign.right, bold: true, color: redPdf),
                ],
              ),
            ],
          ),

          // 7. Rangkuman Metode Pembayaran Tahunan
          pw.SizedBox(height: 14),
          pw.Text(
            '7. RANGKUMAN METODE PEMBAYARAN TAHUN ${snap.year}',
            style: pw.TextStyle(
              fontSize: 9.6,
              fontWeight: pw.FontWeight.bold,
              color: navyPdf,
            ),
          ),
          pw.SizedBox(height: 6),
          if (snap.paymentMethods.isEmpty)
            pw.Text(
              'Tunai: ${_rupiah(snap.totalCash)}  |  Non-Tunai: ${_rupiah(snap.totalNonCash)}  |  Total: ${_rupiah(snap.totalRevenue)}',
              style: pw.TextStyle(fontSize: 8, color: navyPdf, fontWeight: pw.FontWeight.bold),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderPdf, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.0),
                2: pw.FlexColumnWidth(1.1),
                3: pw.FixedColumnWidth(54),
                4: pw.FixedColumnWidth(50),
                5: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: navyPdf),
                  children: [
                    cellText('No', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Metode Pembayaran', bold: true, color: PdfColors.white),
                    cellText('Kategori', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Transaksi', align: pw.TextAlign.center, bold: true, color: PdfColors.white),
                    cellText('Porsi', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                    cellText('Nominal', align: pw.TextAlign.right, bold: true, color: PdfColors.white),
                  ],
                ),
                for (var i = 0; i < snap.paymentMethods.length; i++)
                  () {
                    final pm = snap.paymentMethods[i];
                    final totalPm = snap.paymentMethods.fold<double>(0, (s, x) => s + x.totalNominal);
                    final pct = totalPm > 0 ? ((pm.totalNominal / totalPm) * 100).toStringAsFixed(1) : '0.0';
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: i.isOdd ? zebraBg : PdfColors.white),
                      children: [
                        cellText('${i + 1}', align: pw.TextAlign.center),
                        cellText(pm.metode, bold: true),
                        cellText(pm.isCash ? 'Tunai' : 'Non-Tunai', align: pw.TextAlign.center),
                        cellText('${pm.transactionCount} Trx', align: pw.TextAlign.center),
                        cellText('$pct%', align: pw.TextAlign.right),
                        cellText(_rupiah(pm.totalNominal), align: pw.TextAlign.right, bold: true),
                      ],
                    );
                  }(),
              ],
            ),

          // Tanda Tangan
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
                    '(Admin Keuangan)',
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

  static Future<void> exportPdf(AnnualRevenueSnapshot snap) async {
    final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
    final bytes = await buildPdfBytes(snap, logoBytes: logoBytes);
    await _saveBytes(
      name: 'Laporan_Tahunan_Pendapatan_${snap.year}',
      bytes: bytes,
      ext: 'pdf',
      mime: MimeType.pdf,
    );
    await _catatAudit('Laporan Tahunan & Pendapatan (PDF)', 'Tahun ${snap.year}');
  }

  static Uint8List buildExcelBytes(
    AnnualRevenueSnapshot snap, {
    String? ownerNameOverride,
    DateTime? printedAt,
  }) {
    final now = printedAt ?? DateTime.now();
    final longDate = '${now.day} ${_bulan[now.month - 1]} ${now.year}';
    final ownerName = CelciousReportExport.resolveOwnerName(
      ownerNameOverride ?? OwnerProfileStore.ownerName.value,
    );

    final excel = xl.Excel.createExcel();
    const sheetName = 'Laporan Tahunan';
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    final navyHex = xl.ExcelColor.fromHexString('FF0B2540');
    final subBgHex = xl.ExcelColor.fromHexString('FFEDF4FA');
    final zebraHex = xl.ExcelColor.fromHexString('FFF8FAFC');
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

    const colWidths = [6.0, 16.0, 14.0, 18.0, 18.0, 20.0, 18.0, 14.0, 20.0];
    for (var c = 0; c < colWidths.length; c++) {
      sheet.setColumnWidth(c, colWidths[c]);
    }

    var row = 0;
    writeMerged(row++, 0, 8, kCelciousStoreName, bold: true, size: 15);
    writeMerged(row++, 0, 8, kCelciousAddress, size: 10);
    writeMerged(row++, 0, 8, kCelciousContact, size: 10, bottomBorder: headerDivider);
    row++;
    writeMerged(
      row++,
      0,
      8,
      'LAPORAN TAHUNAN & PENDAPATAN CELCIOUS COFFEE',
      bold: true,
      size: 13,
    );
    writeMerged(row++, 0, 8, 'Periode Tahun ${snap.year}', bold: true, size: 11);
    row++;

    const headers = [
      'No',
      'Bulan',
      'Transaksi',
      'Tunai',
      'Non-Tunai',
      'Pendapatan (Omzet)',
      'Pengeluaran Kas',
      'PPN',
      'Pendapatan Bersih',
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

    for (final m in snap.months) {
      final bg = m.month.isEven ? zebraHex : null;
      final vals = [
        xl.IntCellValue(m.month),
        xl.TextCellValue(AnnualRevenueService.fullMonth(m.month)),
        xl.IntCellValue(m.transactionCount),
        xl.TextCellValue(_rupiah(m.cashRevenue)),
        xl.TextCellValue(_rupiah(m.nonCashRevenue)),
        xl.TextCellValue(_rupiah(m.revenue)),
        xl.TextCellValue(_rupiah(m.expense)),
        xl.TextCellValue(_rupiah(m.tax)),
        xl.TextCellValue(_rupiah(m.netIncome)),
      ];
      const aligns = [
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Left,
        xl.HorizontalAlign.Center,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
        xl.HorizontalAlign.Right,
      ];
      for (var c = 0; c < vals.length; c++) {
        sheet.cell(idx(c, row))
          ..value = vals[c]
          ..cellStyle = bodyStyle(aligns[c], bold: c == 1 || c == 5 || c == 8, bg: bg);
      }
      row++;
    }

    // Baris Total Tahun
    writeMerged(
      row,
      0,
      1,
      'TOTAL TAHUN ${snap.year}',
      bold: true,
      size: 10,
      align: xl.HorizontalAlign.Center,
      bg: subBgHex,
      bordered: true,
    );
    final totals = [
      xl.TextCellValue('${snap.totalTransactions} Trx'),
      xl.TextCellValue(_rupiah(snap.totalCash)),
      xl.TextCellValue(_rupiah(snap.totalNonCash)),
      xl.TextCellValue(_rupiah(snap.totalRevenue)),
      xl.TextCellValue(_rupiah(snap.totalExpense)),
      xl.TextCellValue(_rupiah(snap.totalTax)),
      xl.TextCellValue(_rupiah(snap.totalNetIncome)),
    ];
    for (var i = 0; i < totals.length; i++) {
      sheet.cell(idx(i + 2, row))
        ..value = totals[i]
        ..cellStyle = bodyStyle(
          i == 0 ? xl.HorizontalAlign.Center : xl.HorizontalAlign.Right,
          bold: true,
          bg: subBgHex,
        );
    }
    row += 2;

    writeMerged(row, 0, 2, 'Mengetahui :', size: 10, align: xl.HorizontalAlign.Left);
    writeMerged(row, 6, 8, 'Langkat, $longDate', size: 10, align: xl.HorizontalAlign.Center);
    row += 4;
    writeMerged(row, 6, 8, '($ownerName)', bold: true, size: 10, align: xl.HorizontalAlign.Center);
    row++;
    writeMerged(row, 6, 8, 'Owner', size: 9, align: xl.HorizontalAlign.Center);

    // Sheet 2: Rangkuman Produk Tahunan
    final prodSheet = excel['Rangkuman Produk'];
    const prodWidths = [7.0, 15.0, 26.0, 16.0, 14.0, 20.0, 20.0, 20.0];
    for (var c = 0; c < prodWidths.length; c++) {
      prodSheet.setColumnWidth(c, prodWidths[c]);
    }
    var pRow = 0;
    prodSheet.merge(idx(0, pRow), idx(7, pRow));
    prodSheet.cell(idx(0, pRow++))
      ..value = xl.TextCellValue('RANGKUMAN PENJUALAN PRODUK TAHUN ${snap.year}')
      ..cellStyle = bodyStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    pRow++;
    const prodHeaders = ['No', 'Kelompok', 'Nama Produk', 'Kategori', 'Terjual', 'Omzet', 'Est. HPP', 'Est. Laba'];
    for (var c = 0; c < prodHeaders.length; c++) {
      prodSheet.cell(idx(c, pRow))
        ..value = xl.TextCellValue(prodHeaders[c])
        ..cellStyle = xl.CellStyle(
          bold: true,
          fontSize: 10,
          horizontalAlign: xl.HorizontalAlign.Center,
          backgroundColorHex: navyHex,
          fontColorHex: whiteHex,
          leftBorder: thinBorder,
          rightBorder: thinBorder,
          topBorder: thinBorder,
          bottomBorder: thinBorder,
        );
    }
    pRow++;
    final combinedProd = <({String grp, Map<String, dynamic> d})>[
      for (final p in snap.topProducts) (grp: 'Terlaris', d: p),
      for (final p in snap.slowProducts) (grp: 'Slow Moving', d: p),
    ];
    for (var i = 0; i < combinedProd.length; i++) {
      final p = combinedProd[i].d;
      final vals = [
        xl.IntCellValue(i + 1),
        xl.TextCellValue(combinedProd[i].grp),
        xl.TextCellValue('${p['nama_produk'] ?? '-'}'),
        xl.TextCellValue('${p['kategori'] ?? '-'}'),
        xl.IntCellValue(_num(p['total_terjual']).round()),
        xl.TextCellValue(_rupiah(_num(p['total_omzet']))),
        xl.TextCellValue(_rupiah(_num(p['estimasi_hpp']))),
        xl.TextCellValue(_rupiah(_num(p['estimasi_laba']))),
      ];
      for (var c = 0; c < vals.length; c++) {
        prodSheet.cell(idx(c, pRow))
          ..value = vals[c]
          ..cellStyle = bodyStyle(c >= 5 ? xl.HorizontalAlign.Right : xl.HorizontalAlign.Left);
      }
      pRow++;
    }

    // Sheet 3: Rangkuman Stok & Kas Laci Tahunan
    final stokSheet = excel['Rangkuman Stok & Kas'];
    stokSheet.setColumnWidth(0, 46);
    stokSheet.setColumnWidth(1, 26);
    var sRow = 0;
    stokSheet.merge(idx(0, sRow), idx(1, sRow));
    stokSheet.cell(idx(0, sRow++))
      ..value = xl.TextCellValue('RANGKUMAN KAS LACI & MANAJEMEN STOK TAHUN ${snap.year}')
      ..cellStyle = bodyStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    sRow++;
    final summaryPairs = [
      ['Total Transaksi Lunas', '${snap.totalTransactions} Trx'],
      ['Total Pendapatan (Omzet)', _rupiah(snap.totalRevenue)],
      ['Modal Awal Kas Laci Tercatat', _rupiah(snap.kasModalAwal)],
      ['Penjualan Tunai Masuk ke Kas Laci', _rupiah(snap.totalCash)],
      ['Pemasukan Kas Laci Lainnya', _rupiah(snap.kasPemasukanLain)],
      ['Pengeluaran dari Kas Laci', _rupiah(snap.totalExpense)],
      ['Saldo Kas Laci Akhir / Saat Ini', _rupiah(snap.kasSaldoBersih)],
      ['Total Nilai Persediaan Bahan Baku', _rupiah(snap.totalNilaiPersediaan)],
      ['Total Biaya Restock Tahunan', _rupiah(snap.totalBiayaRestock)],
      ['Total Kerugian Waste Tahunan', _rupiah(snap.totalKerugianWaste)],
      ['Bahan Perlu Restock Prioritas', '${snap.totalBahanPerluRestock} bahan'],
      ['Bahan Overstock (Modal Tertahan)', '${snap.totalBahanOverstock} bahan (${_rupiah(snap.modalTertahanOverstock)})'],
    ];
    for (final pair in summaryPairs) {
      stokSheet.cell(idx(0, sRow))
        ..value = xl.TextCellValue(pair[0])
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Left);
      stokSheet.cell(idx(1, sRow))
        ..value = xl.TextCellValue(pair[1])
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Right, bold: true);
      sRow++;
    }

    // Sheet 4: Pengeluaran Tahunan (Kas Keluar + Belanja Restock)
    final expSheet = excel['Pengeluaran Tahunan'];
    expSheet.setColumnWidth(0, 44);
    expSheet.setColumnWidth(1, 24);
    var eRow = 0;
    expSheet.merge(idx(0, eRow), idx(1, eRow));
    expSheet.cell(idx(0, eRow++))
      ..value = xl.TextCellValue('RINGKASAN PENGELUARAN TAHUN ${snap.year}')
      ..cellStyle = bodyStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    eRow++;
    final expPairs = [
      ['Pengeluaran Kas Laci Operasional (${snap.kasKeluarRows.length} catatan)', _rupiah(snap.totalExpense)],
      ['Belanja / Restock Bahan Baku (${snap.restockExpenseRows.length} catatan)', _rupiah(snap.totalPengeluaranRestock)],
      ['Total Pengeluaran Gabungan', _rupiah(snap.totalPengeluaranGabungan)],
    ];
    for (final pair in expPairs) {
      expSheet.cell(idx(0, eRow))
        ..value = xl.TextCellValue(pair[0])
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Left);
      expSheet.cell(idx(1, eRow))
        ..value = xl.TextCellValue(pair[1])
        ..cellStyle = bodyStyle(xl.HorizontalAlign.Right, bold: true);
      eRow++;
    }

    // Sheet 5: Metode Pembayaran Tahunan
    final pmSheet = excel['Metode Pembayaran'];
    const pmWidths = [6.0, 24.0, 14.0, 14.0, 12.0, 22.0];
    for (var c = 0; c < pmWidths.length; c++) {
      pmSheet.setColumnWidth(c, pmWidths[c]);
    }
    var pmRow = 0;
    pmSheet.merge(idx(0, pmRow), idx(5, pmRow));
    pmSheet.cell(idx(0, pmRow++))
      ..value = xl.TextCellValue('METODE PEMBAYARAN TAHUN ${snap.year}')
      ..cellStyle = bodyStyle(xl.HorizontalAlign.Center, bold: true, bg: subBgHex);
    pmRow++;
    const pmHeaders = ['No', 'Metode Pembayaran', 'Kategori', 'Transaksi', 'Porsi (%)', 'Total Nominal'];
    for (var c = 0; c < pmHeaders.length; c++) {
      pmSheet.cell(idx(c, pmRow))
        ..value = xl.TextCellValue(pmHeaders[c])
        ..cellStyle = xl.CellStyle(
          bold: true,
          fontSize: 10,
          horizontalAlign: xl.HorizontalAlign.Center,
          backgroundColorHex: navyHex,
          fontColorHex: whiteHex,
          leftBorder: thinBorder,
          rightBorder: thinBorder,
          topBorder: thinBorder,
          bottomBorder: thinBorder,
        );
    }
    pmRow++;
    final totalPm = snap.paymentMethods.fold<double>(0, (s, m) => s + m.totalNominal);
    for (var i = 0; i < snap.paymentMethods.length; i++) {
      final m = snap.paymentMethods[i];
      final pct = totalPm > 0 ? '${((m.totalNominal / totalPm) * 100).toStringAsFixed(1)}%' : '0.0%';
      final vals = [
        xl.IntCellValue(i + 1),
        xl.TextCellValue(m.metode),
        xl.TextCellValue(m.isCash ? 'Tunai' : 'Non-Tunai'),
        xl.IntCellValue(m.transactionCount),
        xl.TextCellValue(pct),
        xl.TextCellValue(_rupiah(m.totalNominal)),
      ];
      for (var c = 0; c < vals.length; c++) {
        pmSheet.cell(idx(c, pmRow))
          ..value = vals[c]
          ..cellStyle = bodyStyle(c >= 4 ? xl.HorizontalAlign.Right : xl.HorizontalAlign.Left);
      }
      pmRow++;
    }

    final encoded = excel.encode();
    if (encoded == null) throw Exception('File Excel tahunan gagal dibuat.');
    return Uint8List.fromList(encoded);
  }

  static Future<void> exportExcel(AnnualRevenueSnapshot snap) async {
    final bytes = buildExcelBytes(snap);
    await _saveBytes(
      name: 'Laporan_Tahunan_Pendapatan_${snap.year}',
      bytes: bytes,
      ext: 'xlsx',
      mime: MimeType.microsoftExcel,
    );
    await _catatAudit('Laporan Tahunan & Pendapatan (Excel)', 'Tahun ${snap.year}');
  }
}
