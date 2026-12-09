import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_control_helper.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_management_service.dart';
import 'package:kasir_celcious_coffe/features/owner/presentation/pages/stok/laporan_stok_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/annual_revenue_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_metode_bayar_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_pengeluaran_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_produk_export.dart';
import 'package:kasir_celcious_coffe/ui/widgets/app_branding_logo.dart';

const Color _docNavy = Color(0xFF0B2540);
const Color _docNavyBar = Color(0xFF102A45);
const Color _docLogoBlue = Color(0xFF39648B);
const Color _docPageBg = Color(0xFFDCE9F4);
const Color _docMuted = Color(0xFF64788B);
const Color _docBorder = Color(0xFF8EA4B8);
const Color _docSubBg = Color(0xFFEDF4FA);
const Color _docLightBlueBtn = Color(0xFFA8CBE9);

const List<BoxShadow> _docShadow = [
  BoxShadow(
    color: Color(0x26082640),
    blurRadius: 14,
    offset: Offset(0, 6),
  ),
];

// ============================================================
// 1. PRATINJAU A4: LAPORAN PENJUALAN & ANALISIS PRODUK
// (Desain 100% seragam dengan Laporan Transaksi & Laporan Kas Laci)
// ============================================================

class LaporanProdukA4PreviewPage extends StatefulWidget {
  const LaporanProdukA4PreviewPage({
    super.key,
    required this.dariTanggal,
    required this.sampaiTanggal,
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.locationDate,
  });

  final DateTime dariTanggal;
  final DateTime sampaiTanggal;
  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final String locationDate;

  @override
  State<LaporanProdukA4PreviewPage> createState() =>
      _LaporanProdukA4PreviewPageState();
}

class _LaporanProdukA4PreviewPageState
    extends State<LaporanProdukA4PreviewPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _laporan = const {};
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await StockManagementService.getLaporanStok(
        dariTanggal: _iso(widget.dariTanggal),
        sampaiTanggal: _iso(widget.sampaiTanggal),
      );
      if (!mounted) return;
      setState(() {
        _laporan = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _exportPdf() async {
    if (_exportingPdf || _laporan.isEmpty) return;
    setState(() => _exportingPdf = true);
    try {
      await LaporanProdukExport.exportPdf(
        laporan: _laporan,
        labelPeriode: widget.periodText,
      );
      _snack('Laporan Penjualan Produk (PDF) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exportingExcel || _laporan.isEmpty) return;
    setState(() => _exportingExcel = true);
    try {
      await LaporanProdukExport.exportExcel(
        laporan: _laporan,
        labelPeriode: widget.periodText,
      );
      _snack('Laporan Penjualan Produk (Excel) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh Excel: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Colors.redAccent : _docNavy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  double _num(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  String _qty(num v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: _docPageBg,
      appBar: _buildDocAppBar(
        title: 'LAPORAN PENJUALAN PRODUK CELCIOUS COFFEE',
        isPhone: isPhone,
        exportingPdf: _exportingPdf,
        exportingExcel: _exportingExcel,
        onPdf: _loading || _laporan.isEmpty ? null : _exportPdf,
        onExcel: _loading || _laporan.isEmpty ? null : _exportExcel,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _docNavy))
          : _error != null
              ? _DocErrorView(message: _error!, onRetry: _load)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pad = isPhone ? 12.0 : 28.0;
                    final availableW =
                        (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: Center(
                        child: Container(
                          width: availableW,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: _docShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: availableW < 540
                              ? SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: 680,
                                    child: _buildDocumentBody(),
                                  ),
                                )
                              : _buildDocumentBody(),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildDocumentBody() {
    final ringkasan = (_laporan['ringkasan'] as Map?) ?? {};
    final terlaris = (_laporan['produk_terlaris'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final kurangLaku = (_laporan['produk_kurang_laku'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final totalTerjual = terlaris.fold<double>(
      0,
      (s, p) => s + _num(p['total_terjual']),
    );
    final totalOmzet = terlaris.fold<double>(
          0,
          (s, p) => s + _num(p['total_omzet']),
        ) +
        kurangLaku.fold<double>(0, (s, p) => s + _num(p['total_omzet']));
    final totalHpp = terlaris.fold<double>(
          0,
          (s, p) => s + _num(p['estimasi_hpp']),
        ) +
        kurangLaku.fold<double>(0, (s, p) => s + _num(p['estimasi_hpp']));
    final totalLaba = totalOmzet - totalHpp;
    final porsiDisplay =
        totalTerjual > 0 ? totalTerjual : _num(ringkasan['total_item_terjual']);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocKopSurat(
            storeName: widget.storeName,
            address: widget.address,
            contactLine: widget.contactLine,
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _docNavy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN PENJUALAN & ANALISIS PRODUK CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _docNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${widget.periodText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),

          // 1. Ringkasan Kinerja Produk
          const Text(
            '1. Ringkasan Kinerja Penjualan Produk',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.2),
            },
            children: [
              _headerRow(['Indikator Penjualan Produk', 'Nilai'], [TextAlign.left, TextAlign.right]),
              _kvRow('Total Porsi Terjual (Transaksi Lunas)', '${_qty(porsiDisplay)} porsi'),
              _kvRow('Total Omzet Penjualan Produk', _rp(totalOmzet), shaded: true),
              _kvRow('Estimasi Total HPP Pemakaian Resep', _rp(totalHpp)),
              _kvRow(
                'Estimasi Laba Kotor Produk',
                _rp(totalLaba),
                shaded: true,
                boldValue: true,
                valueColor: totalLaba >= 0 ? const Color(0xFF0F9D75) : const Color(0xFFDC2626),
              ),
              _kvRow(
                'Komposisi Menu',
                '${terlaris.length} Terjual  |  ${kurangLaku.length} Perlu Evaluasi',
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 2. Rincian Produk Terjual & Terlaris
          const Text(
            '2. Rincian Produk Terjual & Terlaris',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (terlaris.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Belum ada penjualan produk lunas pada periode ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.2),
                2: FlexColumnWidth(1.3),
                3: FixedColumnWidth(58),
                4: FlexColumnWidth(1.3),
                5: FlexColumnWidth(1.3),
                6: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Produk', 'Kategori', 'Terjual', 'Omzet', 'Est. HPP', 'Est. Laba'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < terlaris.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${i + 1}', align: TextAlign.center),
                      _docCell('${terlaris[i]['nama_produk'] ?? '-'}', bold: true),
                      _docCell('${terlaris[i]['kategori'] ?? '-'}', color: _docMuted),
                      _docCell('${_qty(_num(terlaris[i]['total_terjual']))}x', align: TextAlign.right, bold: true),
                      _docCell(_rp(_num(terlaris[i]['total_omzet'])), align: TextAlign.right),
                      _docCell(_rp(_num(terlaris[i]['estimasi_hpp'])), align: TextAlign.right),
                      _docCell(
                        _rp(_num(terlaris[i]['estimasi_laba'])),
                        align: TextAlign.right,
                        bold: true,
                        color: const Color(0xFF0F9D75),
                      ),
                    ],
                  ),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('Total', bold: true),
                    _docCell(''),
                    _docCell('${_qty(totalTerjual)}x', align: TextAlign.right, bold: true),
                    _docCell(_rp(totalOmzet), align: TextAlign.right, bold: true),
                    _docCell(_rp(totalHpp), align: TextAlign.right, bold: true),
                    _docCell(
                      _rp(totalLaba),
                      align: TextAlign.right,
                      bold: true,
                      color: const Color(0xFF0F9D75),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 18),

          // 3. Produk Kurang Laku / Perlu Evaluasi
          const Text(
            '3. Produk Kurang Laku / Perlu Evaluasi (Slow Moving)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (kurangLaku.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Semua produk aktif terjual dengan baik pada periode ini.',
                style: TextStyle(
                  color: Color(0xFF0F9D75),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.4),
                2: FlexColumnWidth(1.4),
                3: FixedColumnWidth(58),
                4: FlexColumnWidth(1.3),
                5: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Produk', 'Kategori', 'Terjual', 'Omzet', 'Status'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.center,
                  ],
                ),
                for (var i = 0; i < kurangLaku.length; i++)
                  () {
                    final qty = _num(kurangLaku[i]['total_terjual']);
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell('${kurangLaku[i]['nama_produk'] ?? '-'}', bold: true),
                        _docCell('${kurangLaku[i]['kategori'] ?? '-'}', color: _docMuted),
                        _docCell('${_qty(qty)}x', align: TextAlign.right),
                        _docCell(_rp(_num(kurangLaku[i]['total_omzet'])), align: TextAlign.right),
                        _docCell(
                          qty <= 0 ? 'Belum Terjual' : 'Slow Moving',
                          align: TextAlign.center,
                          bold: true,
                          color: qty <= 0
                              ? const Color(0xFFDC2626)
                              : const Color(0xFFD97706),
                        ),
                      ],
                    );
                  }(),
              ],
            ),

          const SizedBox(height: 32),
          _DocSignatureBlock(
            ownerName: widget.ownerName,
            locationDate: widget.locationDate,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 2. PRATINJAU A4: LAPORAN TAHUNAN TERPADU
// (Merangkum Transaksi, Pendapatan, Kas Laci, Produk & Stok)
// ============================================================

class LaporanTahunanA4PreviewPage extends StatefulWidget {
  const LaporanTahunanA4PreviewPage({
    super.key,
    required this.initialYear,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.locationDate,
  });

  final int initialYear;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final String locationDate;

  @override
  State<LaporanTahunanA4PreviewPage> createState() =>
      _LaporanTahunanA4PreviewPageState();
}

class _LaporanTahunanA4PreviewPageState
    extends State<LaporanTahunanA4PreviewPage> {
  late int _selectedYear;
  bool _loading = true;
  String? _error;
  AnnualRevenueSnapshot? _snapshot;
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialYear;
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final snap = await AnnualRevenueService.fetchYear(_selectedYear);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _exportPdf() async {
    final snap = _snapshot;
    if (snap == null || _exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      await AnnualRevenueExport.exportPdf(snap);
      _snack('Laporan Tahunan ${snap.year} (PDF) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportExcel() async {
    final snap = _snapshot;
    if (snap == null || _exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      await AnnualRevenueExport.exportExcel(snap);
      _snack('Laporan Tahunan ${snap.year} (Excel) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh Excel: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Colors.redAccent : _docNavy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  double _num(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final nowYear = DateTime.now().year;
    final years = [nowYear, nowYear - 1, nowYear - 2];

    return Scaffold(
      backgroundColor: _docPageBg,
      appBar: _buildDocAppBar(
        title: 'LAPORAN TAHUNAN TERPADU $_selectedYear',
        isPhone: isPhone,
        exportingPdf: _exportingPdf,
        exportingExcel: _exportingExcel,
        onPdf: _loading || _snapshot == null ? null : _exportPdf,
        onExcel: _loading || _snapshot == null ? null : _exportExcel,
        extraActions: [
          Center(
            child: Container(
              height: 34,
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedYear,
                  dropdownColor: _docNavy,
                  iconEnabledColor: Colors.white,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                  items: years
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  onChanged: _loading
                      ? null
                      : (y) {
                          if (y == null || y == _selectedYear) return;
                          setState(() => _selectedYear = y);
                          _load();
                        },
                ),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _docNavy))
          : _error != null || _snapshot == null
              ? _DocErrorView(
                  message: _error ?? 'Data tahunan tidak tersedia.',
                  onRetry: _load,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pad = isPhone ? 12.0 : 28.0;
                    final availableW =
                        (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: Center(
                        child: Container(
                          width: availableW,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: _docShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: availableW < 540
                              ? SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: 680,
                                    child: _buildAnnualDocumentBody(_snapshot!),
                                  ),
                                )
                              : _buildAnnualDocumentBody(_snapshot!),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildAnnualDocumentBody(AnnualRevenueSnapshot snap) {
    final maxChart = snap.months.fold<double>(
      0,
      (m, item) => math.max(m, math.max(item.revenue, item.expense)),
    );
    final safeMax = maxChart > 0 ? maxChart : 1.0;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocKopSurat(
            storeName: widget.storeName,
            address: widget.address,
            contactLine: widget.contactLine,
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _docNavy),
          const SizedBox(height: 14),
          Text(
            'LAPORAN TAHUNAN TERPADU CELCIOUS COFFEE (${snap.year})',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _docNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Rangkuman Transaksi, Pendapatan, Kas Laci, Pengeluaran, Metode Bayar, Produk & Stok Tahun ${snap.year}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),

          // 1. Ringkasan Eksekutif Tahunan
          const Text(
            '1. Ringkasan Eksekutif Seluruh Operasional Tahun Berjalan',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.3),
            },
            children: [
              _headerRow(['Ringkasan Lintas Modul', 'Total / Kondisi'], [TextAlign.left, TextAlign.right]),
              _kvRow('Total Transaksi Lunas', '${snap.totalTransactions} Transaksi'),
              _kvRow('Total Pendapatan (Omzet Penjualan)', _rp(snap.totalRevenue), shaded: true, boldValue: true),
              _kvRow('Rincian Tunai / Non-Tunai', '${_rp(snap.totalCash)} / ${_rp(snap.totalNonCash)}'),
              _kvRow(
                'Total Pengeluaran Kas Laci',
                _rp(snap.totalExpense),
                shaded: true,
                valueColor: const Color(0xFFDC2626),
              ),
              _kvRow(
                'Pendapatan Bersih (Omzet - Pengeluaran)',
                _rp(snap.totalNetIncome),
                boldValue: true,
                valueColor: snap.totalNetIncome >= 0 ? const Color(0xFF0F9D75) : const Color(0xFFDC2626),
              ),
              _kvRow('Saldo Kas Laci Bersih Tahunan', _rp(snap.kasSaldoBersih), shaded: true, boldValue: true),
              _kvRow(
                'Total Penjualan Produk (Est. HPP / Laba)',
                '${snap.totalPorsiProduk.round()} porsi (HPP ${_rp(snap.totalHppProduk)} | Laba ${_rp(snap.totalLabaProduk)})',
              ),
              _kvRow(
                'Nilai Persediaan Stok & Belanja Restock',
                'Aset ${_rp(snap.totalNilaiPersediaan)} | Restock ${_rp(snap.totalBiayaRestock)}',
                shaded: true,
              ),
              _kvRow(
                'Kerugian Waste & Kontrol Stok',
                'Waste ${_rp(snap.totalKerugianWaste)} | ${snap.totalBahanPerluRestock} Perlu Restock | ${snap.totalBahanOverstock} Overstock',
              ),
              _kvRow(
                'Total Pengeluaran Gabungan (Kas + Restock)',
                _rp(snap.totalPengeluaranGabungan),
                shaded: true,
                boldValue: true,
                valueColor: const Color(0xFFDC2626),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 2. Grafik Batang 12 Bulan
          const Text(
            '2. Grafik Pendapatan vs Pengeluaran Bulanan (Januari - Desember)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 148,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border.all(color: _docBorder, width: 0.9),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(width: 9, height: 9, color: _docNavy),
                    const SizedBox(width: 5),
                    const Text('Omzet', style: TextStyle(fontSize: 9.5, color: _docMuted)),
                    const SizedBox(width: 14),
                    Container(width: 9, height: 9, color: const Color(0xFFDC2626)),
                    const SizedBox(width: 5),
                    const Text('Pengeluaran', style: TextStyle(fontSize: 9.5, color: _docMuted)),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final m in snap.months)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: 12,
                                      height: m.revenue > 0
                                          ? math.max(3.0, (m.revenue / safeMax) * 86)
                                          : 2,
                                      color: _docNavy,
                                    ),
                                    if (m.expense > 0) ...[
                                      const SizedBox(width: 2),
                                      Container(
                                        width: 7,
                                        height: math.max(3.0, (m.expense / safeMax) * 86),
                                        color: const Color(0xFFDC2626),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AnnualRevenueService.shortMonth(m.month),
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: _docMuted,
                                  fontWeight: FontWeight.w700,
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
          const SizedBox(height: 18),

          // 3. Rekap Transaksi & Pendapatan Bulanan
          const Text(
            '3. Rekap Transaksi & Pendapatan Bulanan (Januari - Desember)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(1.3),
              1: FixedColumnWidth(46),
              2: FlexColumnWidth(1.2),
              3: FlexColumnWidth(1.2),
              4: FlexColumnWidth(1.3),
              5: FlexColumnWidth(1.2),
              6: FlexColumnWidth(1.3),
            },
            children: [
              _headerRow(
                ['Bulan', 'Trx', 'Tunai', 'Non-Tunai', 'Omzet', 'Keluar', 'Bersih'],
                [
                  TextAlign.left,
                  TextAlign.center,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.right,
                ],
              ),
              for (final m in snap.months)
                TableRow(
                  decoration: BoxDecoration(
                    color: m.month.isEven ? const Color(0xFFF8FAFC) : Colors.white,
                  ),
                  children: [
                    _docCell(AnnualRevenueService.fullMonth(m.month), bold: true),
                    _docCell('${m.transactionCount}', align: TextAlign.center),
                    _docCell(_rp(m.cashRevenue), align: TextAlign.right),
                    _docCell(_rp(m.nonCashRevenue), align: TextAlign.right),
                    _docCell(_rp(m.revenue), align: TextAlign.right, bold: true),
                    _docCell(
                      _rp(m.expense),
                      align: TextAlign.right,
                      color: m.expense > 0 ? const Color(0xFFDC2626) : _docMuted,
                    ),
                    _docCell(
                      _rp(m.netIncome),
                      align: TextAlign.right,
                      bold: true,
                      color: m.netIncome >= 0 ? const Color(0xFF0F9D75) : const Color(0xFFDC2626),
                    ),
                  ],
                ),
              TableRow(
                decoration: const BoxDecoration(color: _docSubBg),
                children: [
                  _docCell('TOTAL ${snap.year}', bold: true),
                  _docCell('${snap.totalTransactions}', align: TextAlign.center, bold: true),
                  _docCell(_rp(snap.totalCash), align: TextAlign.right, bold: true),
                  _docCell(_rp(snap.totalNonCash), align: TextAlign.right, bold: true),
                  _docCell(_rp(snap.totalRevenue), align: TextAlign.right, bold: true),
                  _docCell(_rp(snap.totalExpense), align: TextAlign.right, bold: true, color: const Color(0xFFDC2626)),
                  _docCell(
                    _rp(snap.totalNetIncome),
                    align: TextAlign.right,
                    bold: true,
                    color: snap.totalNetIncome >= 0 ? const Color(0xFF0F9D75) : const Color(0xFFDC2626),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 4. Rangkuman Arus Kas Laci Tahunan
          const Text(
            '4. Rangkuman Arus Kas Laci Tahunan',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.3),
            },
            children: [
              _headerRow(['Komponen Kas Laci', 'Nominal'], [TextAlign.left, TextAlign.right]),
              _kvRow('Modal Awal Laci Shift Tercatat', _rp(snap.kasModalAwal)),
              _kvRow(
                'Penjualan Tunai (Cash) Masuk ke Laci',
                _rp(snap.totalCash),
                shaded: true,
                valueColor: const Color(0xFF0F9D75),
              ),
              _kvRow('Pemasukan Kas Laci Lainnya (Non-Penjualan)', _rp(snap.kasPemasukanLain)),
              _kvRow(
                'Total Pengeluaran dari Kas Laci',
                '-${_rp(snap.totalExpense)}',
                shaded: true,
                valueColor: snap.totalExpense > 0 ? const Color(0xFFDC2626) : _docMuted,
              ),
              _kvRow(
                'Saldo Kas Laci Akhir / Saat Ini',
                _rp(snap.kasSaldoBersih),
                boldValue: true,
              ),
            ],
          ),
          if (snap.kasMutasiRows.isNotEmpty) ...[
            const SizedBox(height: 8),
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(1.1),
                2: FlexColumnWidth(2.1),
                3: FixedColumnWidth(72),
                4: FlexColumnWidth(1.2),
              },
              children: [
                _headerRow(
                  ['No', 'Kasir', 'Keterangan Mutasi Kas', 'Jenis', 'Nominal'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.center,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < snap.kasMutasiRows.take(8).length; i++)
                  () {
                    final r = snap.kasMutasiRows[i];
                    final jenis = (r['jenis'] ?? '').toString().toLowerCase();
                    final isKeluar = jenis == 'keluar';
                    final nom = _num(r['jumlah'] ?? r['nominal']);
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell('${r['kasir'] ?? 'Kasir'}'),
                        _docCell('${r['keterangan'] ?? '-'}', bold: true),
                        _docCell(
                          isKeluar ? 'Keluar' : 'Masuk',
                          align: TextAlign.center,
                          bold: true,
                          color: isKeluar
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF0F9D75),
                        ),
                        _docCell(
                          '${isKeluar ? '-' : '+'}${_rp(nom)}',
                          align: TextAlign.right,
                          bold: true,
                          color: isKeluar
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF0F9D75),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          ],
          const SizedBox(height: 18),

          // 5. Rangkuman Penjualan Produk Tahunan
          const Text(
            '5. Rangkuman Penjualan Produk Terlaris Tahun Berjalan',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (snap.topProducts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Belum ada penjualan produk tercatat pada tahun ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.2),
                2: FlexColumnWidth(1.3),
                3: FixedColumnWidth(54),
                4: FlexColumnWidth(1.3),
                5: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Produk', 'Kategori', 'Terjual', 'Omzet', 'Est. Laba'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < snap.topProducts.take(8).length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${i + 1}', align: TextAlign.center),
                      _docCell('${snap.topProducts[i]['nama_produk'] ?? '-'}', bold: true),
                      _docCell('${snap.topProducts[i]['kategori'] ?? '-'}', color: _docMuted),
                      _docCell('${_num(snap.topProducts[i]['total_terjual']).round()}x', align: TextAlign.right, bold: true),
                      _docCell(_rp(_num(snap.topProducts[i]['total_omzet'])), align: TextAlign.right),
                      _docCell(
                        _rp(_num(snap.topProducts[i]['estimasi_laba'])),
                        align: TextAlign.right,
                        bold: true,
                        color: const Color(0xFF0F9D75),
                      ),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: 18),

          // 6. Rangkuman Manajemen Stok & Waste Tahunan
          const Text(
            '6. Rangkuman Manajemen Stok & Bahan Baku Terpakai',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (snap.topUsedIngredients.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Belum ada pemakaian bahan baku dari transaksi kasir pada tahun ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.2),
                2: FlexColumnWidth(1.3),
                3: FlexColumnWidth(1.3),
                4: FlexColumnWidth(1.1),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Bahan Baku', 'Terpakai', 'Sisa Stok', 'Status'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.center,
                  ],
                ),
                for (var i = 0; i < snap.topUsedIngredients.take(8).length; i++)
                  () {
                    final b = snap.topUsedIngredients[i];
                    final sat = b['satuan'] ?? '';
                    final st = '${b['status_stok'] ?? 'aman'}'.toUpperCase();
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell('${b['nama_bahan_baku'] ?? '-'}', bold: true),
                        _docCell('${_num(b['total_pemakaian']).round()} $sat', align: TextAlign.right),
                        _docCell('${_num(b['stok_tersedia']).round()} $sat', align: TextAlign.right),
                        _docCell(
                          st,
                          align: TextAlign.center,
                          bold: true,
                          color: st == 'HABIS'
                              ? const Color(0xFFDC2626)
                              : st == 'MENIPIS'
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF0F9D75),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          const SizedBox(height: 18),

          // 7. Rangkuman Pengeluaran Tahunan (Kas Keluar + Belanja/Restock Bahan Baku)
          const Text(
            '7. Rangkuman Pengeluaran Tahunan (Kas Keluar & Belanja Stok)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.3),
            },
            children: [
              _headerRow(
                ['Komponen Pengeluaran Tahun ${snap.year}', 'Nominal'],
                [TextAlign.left, TextAlign.right],
              ),
              _kvRow(
                'Pengeluaran Kas Laci Operasional (${snap.kasKeluarRows.length} catatan)',
                _rp(snap.totalExpense),
                valueColor: const Color(0xFFDC2626),
              ),
              _kvRow(
                'Belanja / Restock Bahan Baku (${snap.restockExpenseRows.length} catatan)',
                _rp(snap.totalPengeluaranRestock),
                shaded: true,
              ),
              _kvRow(
                'Total Pengeluaran Gabungan Tahun ${snap.year}',
                _rp(snap.totalPengeluaranGabungan),
                boldValue: true,
                valueColor: const Color(0xFFDC2626),
              ),
            ],
          ),
          if (snap.restockExpenseRows.isNotEmpty) ...[
            const SizedBox(height: 8),
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.0),
                2: FlexColumnWidth(1.2),
                3: FlexColumnWidth(1.3),
                4: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Belanja Bahan Baku', 'Jumlah', 'Supplier', 'Biaya'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.left,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < snap.restockExpenseRows.take(6).length; i++)
                  () {
                    final r = snap.restockExpenseRows[i];
                    final nama = (r['bahan_baku'] is Map
                                ? r['bahan_baku']['nama_bahan_baku']
                                : r['nama_bahan_baku'])
                            ?.toString() ??
                        'Bahan Baku';
                    final sat = (r['satuan'] ??
                            (r['bahan_baku'] is Map
                                ? r['bahan_baku']['satuan']
                                : ''))
                        .toString();
                    final qty = _num(r['jumlah']).round();
                    final biaya = _num(r['total_harga'] ?? r['harga_beli']);
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell(nama, bold: true),
                        _docCell('$qty $sat', align: TextAlign.right),
                        _docCell('${r['supplier'] ?? '-'}', color: _docMuted),
                        _docCell(_rp(biaya), align: TextAlign.right, bold: true),
                      ],
                    );
                  }(),
              ],
            ),
          ],
          const SizedBox(height: 18),

          // 8. Rangkuman Metode Pembayaran Tahunan
          const Text(
            '8. Rangkuman Metode Pembayaran Tahun Berjalan',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (snap.paymentMethods.isEmpty)
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FlexColumnWidth(2.2),
                1: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['Kanal Pembayaran', 'Total Nominal'],
                  [TextAlign.left, TextAlign.right],
                ),
                _kvRow('Tunai (Cash)', _rp(snap.totalCash), valueColor: const Color(0xFF0F9D75)),
                _kvRow('Non-Tunai (QRIS / Transfer)', _rp(snap.totalNonCash), shaded: true, valueColor: const Color(0xFF0B6285)),
                _kvRow('Total Pendapatan', _rp(snap.totalRevenue), boldValue: true),
              ],
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.0),
                2: FlexColumnWidth(1.2),
                3: FixedColumnWidth(68),
                4: FixedColumnWidth(68),
                5: FlexColumnWidth(1.4),
              },
              children: [
                _headerRow(
                  ['No', 'Metode Pembayaran', 'Kategori', 'Transaksi', 'Porsi', 'Total Nominal'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.center,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < snap.paymentMethods.length; i++)
                  () {
                    final pm = snap.paymentMethods[i];
                    final totalPm = snap.paymentMethods
                        .fold<double>(0, (s, m) => s + m.totalNominal);
                    final pct = totalPm > 0
                        ? '${((pm.totalNominal / totalPm) * 100).toStringAsFixed(1)}%'
                        : '0.0%';
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell(pm.metode, bold: true),
                        _docCell(
                          pm.isCash ? 'Tunai' : 'Non-Tunai',
                          align: TextAlign.center,
                          color: pm.isCash
                              ? const Color(0xFF0F9D75)
                              : const Color(0xFF0B6285),
                        ),
                        _docCell('${pm.transactionCount}x', align: TextAlign.right),
                        _docCell(pct, align: TextAlign.right, color: _docMuted),
                        _docCell(_rp(pm.totalNominal), align: TextAlign.right, bold: true),
                      ],
                    );
                  }(),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('TOTAL KESELURUHAN', bold: true),
                    _docCell(''),
                    _docCell(
                      '${snap.paymentMethods.fold<int>(0, (s, m) => s + m.transactionCount)}x',
                      align: TextAlign.right,
                      bold: true,
                    ),
                    _docCell('100%', align: TextAlign.right, bold: true),
                    _docCell(
                      _rp(snap.paymentMethods.fold<double>(0, (s, m) => s + m.totalNominal)),
                      align: TextAlign.right,
                      bold: true,
                    ),
                  ],
                ),
              ],
            ),

          const SizedBox(height: 32),
          _DocSignatureBlock(
            ownerName: widget.ownerName,
            locationDate: widget.locationDate,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 3. PRATINJAU A4: LAPORAN MANAJEMEN & KONTROL STOK
// (Desain 100% seragam dengan Transaksi, Kas Laci, Produk, & Tahunan)
// ============================================================

class LaporanStokA4PreviewPage extends StatefulWidget {
  const LaporanStokA4PreviewPage({
    super.key,
    required this.dariTanggal,
    required this.sampaiTanggal,
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.locationDate,
  });

  final DateTime dariTanggal;
  final DateTime sampaiTanggal;
  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final String locationDate;

  @override
  State<LaporanStokA4PreviewPage> createState() =>
      _LaporanStokA4PreviewPageState();
}

class _LaporanStokA4PreviewPageState extends State<LaporanStokA4PreviewPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _laporan = const {};
  Map<int, double> _customMaxMap = const {};
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        StockManagementService.getLaporanStok(
          dariTanggal: _iso(widget.dariTanggal),
          sampaiTanggal: _iso(widget.sampaiTanggal),
        ),
        StockControlHelper.loadCustomMaxStocks(),
      ]);
      if (!mounted) return;
      setState(() {
        _laporan = results[0] as Map<String, dynamic>;
        _customMaxMap = results[1] as Map<int, double>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _exportPdf() async {
    if (_exportingPdf || _laporan.isEmpty) return;
    setState(() => _exportingPdf = true);
    try {
      await LaporanStokExport.exportPdf(
        laporan: _laporan,
        labelPeriode: widget.periodText,
      );
      _snack('Laporan Manajemen Stok (PDF) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exportingExcel || _laporan.isEmpty) return;
    setState(() => _exportingExcel = true);
    try {
      await LaporanStokExport.exportExcel(
        laporan: _laporan,
        labelPeriode: widget.periodText,
      );
      _snack('Laporan Manajemen Stok (Excel) berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh Excel: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Colors.redAccent : _docNavy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  double _num(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  String _qty(num v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  Color _colorForLevel(StockControlLevel lvl) {
    switch (lvl) {
      case StockControlLevel.habis:
        return const Color(0xFFDC2626);
      case StockControlLevel.menipis:
      case StockControlLevel.mendekatiMinimum:
        return const Color(0xFFD97706);
      case StockControlLevel.berlebih:
        return const Color(0xFF4F46E5);
      case StockControlLevel.aman:
        return const Color(0xFF0F9D75);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: _docPageBg,
      appBar: _buildDocAppBar(
        title: 'LAPORAN MANAJEMEN STOK CELCIOUS COFFEE',
        isPhone: isPhone,
        exportingPdf: _exportingPdf,
        exportingExcel: _exportingExcel,
        onPdf: _loading || _laporan.isEmpty ? null : _exportPdf,
        onExcel: _loading || _laporan.isEmpty ? null : _exportExcel,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _docNavy))
          : _error != null
              ? _DocErrorView(message: _error!, onRetry: _load)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pad = isPhone ? 12.0 : 28.0;
                    final availableW =
                        (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: Center(
                        child: Container(
                          width: availableW,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: _docShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: availableW < 540
                              ? SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: 680,
                                    child: _buildStockDocumentBody(),
                                  ),
                                )
                              : _buildStockDocumentBody(),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildStockDocumentBody() {
    final ringkasan = (_laporan['ringkasan'] as Map?) ?? {};
    final cepatHabis = (_laporan['bahan_cepat_habis'] as List? ?? const [])
        .whereType<Map>()
        .where((b) => _num(b['total_pemakaian']) > 0)
        .toList();
    final terbuang = (_laporan['bahan_terbuang'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final rekap = (_laporan['rekap_bahan'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    final evaluatedMap = <String, StockControlEvaluation>{};
    final evaluations = <StockControlEvaluation>[];
    for (final raw in rekap) {
      final stokVal = _num(raw['stok_tersedia'] ?? raw['stok']);
      final nilaiVal = _num(raw['nilai_persediaan']);
      final hargaBeli = _num(raw['harga_beli']) > 0
          ? _num(raw['harga_beli'])
          : (stokVal > 0 ? nilaiVal / stokVal : 0.0);
      final eval = StockControlHelper.evaluate(
        {...raw, 'stok': stokVal, 'harga_beli': hargaBeli},
        customMaxMap: _customMaxMap,
      );
      evaluations.add(eval);
      evaluatedMap[eval.nama.toLowerCase()] = eval;
    }

    final perluRestock = evaluations.where((e) => e.perluRestock).toList()
      ..sort((a, b) => a.level.index.compareTo(b.level.index));
    final overstockList = evaluations.where((e) => e.isOverstock).toList()
      ..sort((a, b) => b.modalBerlebih.compareTo(a.modalBerlebih));
    final totalEstBiayaRestock = perluRestock.fold<double>(
      0,
      (s, e) => s + e.estimasiBiayaRestock,
    );
    final totalModalBerlebih = overstockList.fold<double>(
      0,
      (s, e) => s + e.modalBerlebih,
    );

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
        final ra = evaluatedMap[na] != null
            ? statusRank(evaluatedMap[na]!.level)
            : 4;
        final rb = evaluatedMap[nb] != null
            ? statusRank(evaluatedMap[nb]!.level)
            : 4;
        return ra != rb ? ra.compareTo(rb) : na.compareTo(nb);
      });

    final totalNilaiRekap = rekapSorted.fold<double>(
      0,
      (s, b) => s + _num(b['nilai_persediaan']),
    );
    final countHabis =
        evaluations.where((e) => e.level == StockControlLevel.habis).length;
    final countMenipis =
        evaluations.where((e) => e.level == StockControlLevel.menipis).length;
    final countHampirMin = evaluations
        .where((e) => e.level == StockControlLevel.mendekatiMinimum)
        .length;
    final countAman =
        evaluations.where((e) => e.level == StockControlLevel.aman).length;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocKopSurat(
            storeName: widget.storeName,
            address: widget.address,
            contactLine: widget.contactLine,
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _docNavy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN MANAJEMEN & KONTROL STOK CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _docNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${widget.periodText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),

          // 1. Ringkasan Persediaan & Kontrol Stok
          const Text(
            '1. Ringkasan Persediaan & Kontrol Stok Bahan Baku',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.3),
            },
            children: [
              _headerRow(['Indikator Manajemen Stok', 'Nilai / Kondisi'], [TextAlign.left, TextAlign.right]),
              _kvRow('Total Nilai Aset Persediaan Bahan Baku', _rp(_num(ringkasan['total_nilai_persediaan'])), boldValue: true),
              _kvRow('Total Biaya Pembelian (Restock)', _rp(_num(ringkasan['total_biaya_pembelian'])), shaded: true),
              _kvRow(
                'Estimasi Belanja Restock Prioritas',
                '${_rp(totalEstBiayaRestock)} (${perluRestock.length} bahan)',
                valueColor: perluRestock.isEmpty ? const Color(0xFF0F9D75) : const Color(0xFFD97706),
                boldValue: true,
              ),
              _kvRow(
                'Modal Tertahan Overstock (Stok Berlebih)',
                '${_rp(totalModalBerlebih)} (${overstockList.length} bahan)',
                shaded: true,
                valueColor: overstockList.isEmpty ? const Color(0xFF0F9D75) : const Color(0xFF4F46E5),
              ),
              _kvRow(
                'Total Kerugian Bahan Terbuang (Waste)',
                _rp(_num(ringkasan['total_kerugian_waste'])),
                valueColor: _num(ringkasan['total_kerugian_waste']) > 0
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF0F9D75),
              ),
              _kvRow(
                'Sebaran Status Kontrol Stok',
                '$countAman Aman  |  $countHampirMin Hampir Min  |  $countMenipis Menipis  |  $countHabis Habis  |  ${overstockList.length} Berlebih',
                shaded: true,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 2. Daftar Belanja Prioritas (Berbasis Stok Minimum)
          const Text(
            '2. Daftar Belanja Prioritas (Berbasis Stok Minimum)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (perluRestock.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Semua bahan baku berada di atas batas peringatan dini. Belum diperlukan belanja restock.',
                style: TextStyle(
                  color: Color(0xFF0F9D75),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(28),
                1: FlexColumnWidth(2.2),
                2: FlexColumnWidth(1.1),
                3: FlexColumnWidth(1.0),
                4: FlexColumnWidth(1.1),
                5: FlexColumnWidth(1.2),
                6: FlexColumnWidth(1.1),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Bahan', 'Sisa', 'Min', 'Saran Beli', 'Est. Biaya', 'Status'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.center,
                  ],
                ),
                for (var i = 0; i < perluRestock.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${i + 1}', align: TextAlign.center),
                      _docCell(perluRestock[i].nama, bold: true),
                      _docCell('${_qty(perluRestock[i].stok)} ${perluRestock[i].satuan}', align: TextAlign.right),
                      _docCell('${_qty(perluRestock[i].stokMinimum)} ${perluRestock[i].satuan}', align: TextAlign.right),
                      _docCell('+${_qty(perluRestock[i].saranJumlahRestock)} ${perluRestock[i].satuan}', align: TextAlign.right, bold: true),
                      _docCell(_rp(perluRestock[i].estimasiBiayaRestock), align: TextAlign.right),
                      _docCell(
                        perluRestock[i].statusLabel.toUpperCase(),
                        align: TextAlign.center,
                        bold: true,
                        color: _colorForLevel(perluRestock[i].level),
                      ),
                    ],
                  ),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('TOTAL ESTIMASI BELANJA', bold: true),
                    _docCell(''),
                    _docCell(''),
                    _docCell('${perluRestock.length} Bahan', align: TextAlign.right, bold: true),
                    _docCell(_rp(totalEstBiayaRestock), align: TextAlign.right, bold: true),
                    _docCell('PRIORITAS', align: TextAlign.center, bold: true, color: const Color(0xFFD97706)),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 18),

          // 3. Kontrol Overstock (Stok Berlebih)
          if (overstockList.isNotEmpty) ...[
            const Text(
              '3. Kontrol Stok Berlebih / Overstock (Tunda Restock)',
              style: TextStyle(
                color: _docNavy,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(28),
                1: FlexColumnWidth(2.2),
                2: FlexColumnWidth(1.1),
                3: FlexColumnWidth(1.1),
                4: FlexColumnWidth(1.1),
                5: FlexColumnWidth(1.2),
              },
              children: [
                _headerRow(
                  ['No', 'Nama Bahan', 'Stok', 'Maks', 'Kelebihan', 'Modal Tertahan'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < overstockList.take(8).length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${i + 1}', align: TextAlign.center),
                      _docCell(overstockList[i].nama, bold: true),
                      _docCell('${_qty(overstockList[i].stok)} ${overstockList[i].satuan}', align: TextAlign.right),
                      _docCell('${_qty(overstockList[i].stokMaksimum)} ${overstockList[i].satuan}', align: TextAlign.right),
                      _docCell(
                        '+${_qty(overstockList[i].stok - overstockList[i].stokMaksimum)} ${overstockList[i].satuan}',
                        align: TextAlign.right,
                      ),
                      _docCell(
                        _rp(overstockList[i].modalBerlebih),
                        align: TextAlign.right,
                        bold: true,
                        color: const Color(0xFF4F46E5),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],

          // 4. Pemakaian Bahan Baku dari Transaksi Kasir
          const Text(
            '4. Pemakaian Bahan Baku dari Transaksi Kasir',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (cepatHabis.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Belum ada pemakaian bahan baku dari transaksi kasir pada periode ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FlexColumnWidth(2.2),
                1: FlexColumnWidth(1.1),
                2: FlexColumnWidth(1.1),
                3: FlexColumnWidth(1.1),
                4: FlexColumnWidth(1.2),
                5: FlexColumnWidth(1.0),
              },
              children: [
                _headerRow(
                  ['Nama Bahan', 'Terpakai', 'Sisa Stok', 'Rata/Hari', 'Ketahanan', 'Status'],
                  [
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.center,
                  ],
                ),
                for (var i = 0; i < cepatHabis.length; i++)
                  () {
                    final b = cepatHabis[i];
                    final sat = b['satuan'] ?? '';
                    final nama = (b['nama_bahan_baku'] ?? '-').toString();
                    final eval = evaluatedMap[nama.trim().toLowerCase()];
                    final estNum = _num(b['estimasi_habis_hari']);
                    final estText = b['estimasi_habis_hari'] == null
                        ? '-'
                        : (estNum > 90 ? '> 90 hari (Aman)' : '${_qty(estNum)} hari');
                    final lvl = eval?.level ?? StockControlLevel.aman;
                    return TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell(nama, bold: true),
                        _docCell('${_qty(_num(b['total_pemakaian']))} $sat', align: TextAlign.right),
                        _docCell('${_qty(_num(b['stok_tersedia']))} $sat', align: TextAlign.right),
                        _docCell('${_qty(_num(b['rata_pemakaian_harian']))} $sat', align: TextAlign.right),
                        _docCell(estText, align: TextAlign.right),
                        _docCell(
                          (eval?.statusLabel ?? '${b['status_stok'] ?? 'aman'}').toUpperCase(),
                          align: TextAlign.center,
                          bold: true,
                          color: _colorForLevel(lvl),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          const SizedBox(height: 18),

          // 5. Bahan Terbuang / Waste
          const Text(
            '5. Bahan Terbuang / Rusak / Kedaluwarsa (Waste)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (terbuang.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Tidak ada bahan baku terbuang / rusak pada periode ini (0% waste).',
                style: TextStyle(
                  color: Color(0xFF0F9D75),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FlexColumnWidth(2.0),
                1: FlexColumnWidth(1.1),
                2: FlexColumnWidth(1.1),
                3: FlexColumnWidth(1.2),
                4: FlexColumnWidth(1.8),
              },
              children: [
                _headerRow(
                  ['Nama Bahan', 'Alasan', 'Jumlah', 'Est. Kerugian', 'Catatan'],
                  [
                    TextAlign.left,
                    TextAlign.center,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.left,
                  ],
                ),
                for (var i = 0; i < terbuang.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${terbuang[i]['nama_bahan_baku'] ?? '-'}', bold: true),
                      _docCell('${terbuang[i]['alasan'] ?? '-'}'.toUpperCase(), align: TextAlign.center),
                      _docCell('${_qty(_num(terbuang[i]['total_jumlah']))} ${terbuang[i]['satuan'] ?? ''}', align: TextAlign.right),
                      _docCell(_rp(_num(terbuang[i]['estimasi_kerugian'])), align: TextAlign.right, color: const Color(0xFFDC2626), bold: true),
                      _docCell('${terbuang[i]['catatan'] ?? '-'}', color: _docMuted),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: 18),

          // 6. Rekap Lengkap Persediaan Bahan Baku
          const Text(
            '6. Rekap Lengkap Persediaan Bahan Baku (Urutan Prioritas Status)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FixedColumnWidth(26),
              1: FlexColumnWidth(2.1),
              2: FlexColumnWidth(1.2),
              3: FlexColumnWidth(1.1),
              4: FlexColumnWidth(1.0),
              5: FlexColumnWidth(1.0),
              6: FlexColumnWidth(1.2),
              7: FlexColumnWidth(1.0),
            },
            children: [
              _headerRow(
                ['No', 'Nama Bahan', 'Kategori', 'Stok', 'Min', 'Maks', 'Nilai Aset', 'Status'],
                [
                  TextAlign.center,
                  TextAlign.left,
                  TextAlign.left,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.right,
                  TextAlign.center,
                ],
              ),
              for (var i = 0; i < rekapSorted.length; i++)
                () {
                  final b = rekapSorted[i];
                  final sat = b['satuan'] ?? '';
                  final nama = (b['nama_bahan_baku'] ?? '-').toString();
                  final eval = evaluatedMap[nama.trim().toLowerCase()];
                  final lvl = eval?.level ?? StockControlLevel.aman;
                  final maxVal = eval?.stokMaksimum ?? (_num(b['stok_minimum']) * 3);
                  return TableRow(
                    decoration: BoxDecoration(
                      color: i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                    ),
                    children: [
                      _docCell('${i + 1}', align: TextAlign.center),
                      _docCell(nama, bold: lvl != StockControlLevel.aman),
                      _docCell('${b['kategori'] ?? '-'}', color: _docMuted),
                      _docCell('${_qty(_num(b['stok_tersedia']))} $sat', align: TextAlign.right),
                      _docCell('${_qty(_num(b['stok_minimum']))} $sat', align: TextAlign.right),
                      _docCell('${_qty(maxVal)} $sat', align: TextAlign.right, color: _docMuted),
                      _docCell(_rp(_num(b['nilai_persediaan'])), align: TextAlign.right),
                      _docCell(
                        (eval?.statusLabel ?? '${b['status_stok'] ?? 'aman'}').toUpperCase(),
                        align: TextAlign.center,
                        bold: true,
                        color: _colorForLevel(lvl),
                      ),
                    ],
                  );
                }(),
              TableRow(
                decoration: const BoxDecoration(color: _docSubBg),
                children: [
                  _docCell(''),
                  _docCell('TOTAL NILAI PERSEDIAAN (${rekapSorted.length} BAHAN)', bold: true),
                  _docCell(''),
                  _docCell(''),
                  _docCell(''),
                  _docCell(''),
                  _docCell(_rp(totalNilaiRekap), align: TextAlign.right, bold: true),
                  _docCell(''),
                ],
              ),
            ],
          ),

          const SizedBox(height: 32),
          _DocSignatureBlock(
            ownerName: widget.ownerName,
            locationDate: widget.locationDate,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HELPER BERSAMA UNTUK HALAMAN PRATINJAU A4
// ============================================================

PreferredSizeWidget _buildDocAppBar({
  required String title,
  required bool isPhone,
  required bool exportingPdf,
  required bool exportingExcel,
  required VoidCallback? onPdf,
  required VoidCallback? onExcel,
  List<Widget> extraActions = const [],
}) {
  return AppBar(
    backgroundColor: _docNavy,
    foregroundColor: Colors.white,
    elevation: 2,
    titleSpacing: 4,
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: isPhone ? 13 : 15,
        fontWeight: FontWeight.w700,
      ),
    ),
    actions: [
      ...extraActions,
      if (isPhone) ...[
        IconButton(
          tooltip: 'Unduh PDF',
          onPressed: onPdf,
          icon: exportingPdf
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.picture_as_pdf_rounded),
        ),
        IconButton(
          tooltip: 'Unduh Excel',
          onPressed: onExcel,
          icon: exportingExcel
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.table_chart_rounded),
        ),
      ] else ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: FilledButton.icon(
            onPressed: onPdf,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _docNavy,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: exportingPdf
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded, size: 17),
            label: const Text(
              'Unduh PDF',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: FilledButton.icon(
            onPressed: onExcel,
            style: FilledButton.styleFrom(
              backgroundColor: _docLightBlueBtn,
              foregroundColor: _docNavy,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: exportingExcel
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _docNavy,
                    ),
                  )
                : const Icon(Icons.table_chart_rounded, size: 17),
            label: const Text(
              'Unduh Excel',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 14),
      ],
    ],
  );
}

class _DocKopSurat extends StatelessWidget {
  const _DocKopSurat({
    required this.storeName,
    required this.address,
    required this.contactLine,
  });

  final String storeName;
  final String address;
  final String contactLine;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: const BoxDecoration(
            color: _docLogoBlue,
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          child: const AppBrandingLogo(
            height: 60,
            fit: BoxFit.cover,
            fallbackIcon: Icons.local_cafe_rounded,
            fallbackIconSize: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                storeName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _docNavy,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                address,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _docMuted,
                  fontSize: 10.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                contactLine,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _docMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 74),
      ],
    );
  }
}

class _DocSignatureBlock extends StatelessWidget {
  const _DocSignatureBlock({
    required this.ownerName,
    required this.locationDate,
  });

  final String ownerName;
  final String locationDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Mengetahui :',
              style: TextStyle(
                color: _docNavy,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              locationDate,
              style: const TextStyle(
                color: _docNavy,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 48),
        Align(
          alignment: Alignment.centerRight,
          child: Column(
            children: [
              Text(
                '($ownerName)',
                style: const TextStyle(
                  color: _docNavy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'Owner',
                style: TextStyle(
                  color: _docMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DocErrorView extends StatelessWidget {
  const _DocErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 42),
            const SizedBox(height: 10),
            Text(
              'Gagal memuat laporan:\n$message',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _docNavy, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(backgroundColor: _docNavy),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

TableRow _headerRow(List<String> titles, List<TextAlign> aligns) {
  return TableRow(
    decoration: const BoxDecoration(color: _docNavyBar),
    children: [
      for (var i = 0; i < titles.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
          child: Text(
            titles[i],
            textAlign: aligns[i],
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
    ],
  );
}

TableRow _kvRow(
  String label,
  String value, {
  bool shaded = false,
  bool boldValue = false,
  Color? valueColor,
}) {
  return TableRow(
    decoration: BoxDecoration(
      color: shaded ? const Color(0xFFF8FAFC) : Colors.white,
    ),
    children: [
      _docCell(label),
      _docCell(
        value,
        align: TextAlign.right,
        bold: boldValue,
        color: valueColor,
      ),
    ],
  );
}

Widget _docCell(
  String text, {
  TextAlign align = TextAlign.left,
  bool bold = false,
  Color? color,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
    child: Text(
      text,
      textAlign: align,
      style: TextStyle(
        color: color ?? (bold ? _docNavy : const Color(0xFF1D3247)),
        fontSize: 10.5,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

// ============================================================
// 4. PRATINJAU A4: LAPORAN PENGELUARAN
// (Pengeluaran Kas Laci + Belanja/Restock Bahan Baku)
// ============================================================

class LaporanPengeluaranA4PreviewPage extends StatefulWidget {
  const LaporanPengeluaranA4PreviewPage({
    super.key,
    required this.dariTanggal,
    required this.sampaiTanggal,
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.locationDate,
  });

  final DateTime dariTanggal;
  final DateTime sampaiTanggal;
  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final String locationDate;

  @override
  State<LaporanPengeluaranA4PreviewPage> createState() =>
      _LaporanPengeluaranA4PreviewPageState();
}

class _LaporanPengeluaranA4PreviewPageState
    extends State<LaporanPengeluaranA4PreviewPage> {
  bool _loading = true;
  String? _error;
  bool _exportingPdf = false;
  bool _exportingExcel = false;
  List<Map<String, dynamic>> _kasKeluarRows = const [];
  List<Map<String, dynamic>> _restockRows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0.0;
  }

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  String _qty(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);

  String _fmtDt(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw.trim();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $h:$min';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final isoDari = _iso(widget.dariTanggal);
      final isoSampai = _iso(widget.sampaiTanggal);
      final results = await Future.wait([
        ApiService.get(
          'laporan/kas-laci',
          query: {'dari_tanggal': isoDari, 'sampai_tanggal': isoSampai},
        ),
        StockManagementService.getRiwayatStok(
          jenis: 'masuk',
          dariTanggal: isoDari,
          sampaiTanggal: isoSampai,
          limit: 200,
        ),
      ]);

      final kasRes = results[0] as Map<String, dynamic>;
      final kasData = kasRes['data'] is Map
          ? Map<String, dynamic>.from(kasRes['data'] as Map)
          : <String, dynamic>{};
      final baris = (kasData['baris'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => (e['jenis'] ?? '').toString().toLowerCase() == 'keluar')
          .toList();

      final restockRaw = (results[1] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => _num(e['total_harga'] ?? e['harga_beli']) > 0)
          .toList();

      if (!mounted) return;
      setState(() {
        _kasKeluarRows = baris;
        _restockRows = restockRaw;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    setState(() => _exportingPdf = true);
    try {
      await LaporanPengeluaranExport.exportPdf(
        kasKeluarRows: _kasKeluarRows,
        restockRows: _restockRows,
        labelPeriode: widget.periodText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF Laporan Pengeluaran berhasil diunduh'),
            backgroundColor: Color(0xFF0B2540),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _downloadExcel() async {
    setState(() => _exportingExcel = true);
    try {
      await LaporanPengeluaranExport.exportExcel(
        kasKeluarRows: _kasKeluarRows,
        restockRows: _restockRows,
        labelPeriode: widget.periodText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Excel Laporan Pengeluaran berhasil diunduh'),
            backgroundColor: Color(0xFF0B2540),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      backgroundColor: _docPageBg,
      appBar: _buildDocAppBar(
        title: 'Pratinjau Laporan Pengeluaran',
        isPhone: isPhone,
        exportingPdf: _exportingPdf,
        exportingExcel: _exportingExcel,
        onPdf: (_loading || _error != null || _exportingPdf)
            ? null
            : _downloadPdf,
        onExcel: (_loading || _error != null || _exportingExcel)
            ? null
            : _downloadExcel,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _docNavy))
          : _error != null
              ? _DocErrorView(message: _error!, onRetry: _load)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pad = constraints.maxWidth < 600 ? 12.0 : 24.0;
                    final availableW =
                        (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: Center(
                        child: Container(
                          width: availableW,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: _docShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: availableW < 540
                              ? SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: 680,
                                    child: _buildDocumentBody(),
                                  ),
                                )
                              : _buildDocumentBody(),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildDocumentBody() {
    final totalKasKeluar = _kasKeluarRows.fold<double>(
      0,
      (s, r) => s + _num(r['jumlah'] ?? r['nominal']),
    );
    final totalRestock = _restockRows.fold<double>(
      0,
      (s, r) => s + _num(r['total_harga'] ?? r['harga_beli']),
    );
    final totalGabungan = totalKasKeluar + totalRestock;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocKopSurat(
            storeName: widget.storeName,
            address: widget.address,
            contactLine: widget.contactLine,
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _docNavy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN PENGELUARAN OPERASIONAL & STOK CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _docNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${widget.periodText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _docMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            '1. Ringkasan Total Pengeluaran',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.4),
              1: FlexColumnWidth(1.5),
            },
            children: [
              _headerRow(
                ['Komponen Pengeluaran', 'Nominal'],
                [TextAlign.left, TextAlign.right],
              ),
              _kvRow(
                'Pengeluaran Kas Laci (${_kasKeluarRows.length} transaksi)',
                _rp(totalKasKeluar),
              ),
              _kvRow(
                'Belanja / Restock Bahan Baku (${_restockRows.length} transaksi)',
                _rp(totalRestock),
                shaded: true,
              ),
              _kvRow(
                'Total Pengeluaran Keseluruhan',
                _rp(totalGabungan),
                boldValue: true,
                valueColor: const Color(0xFFDC2626),
              ),
            ],
          ),
          const SizedBox(height: 18),

          const Text(
            '2. Rincian Pengeluaran Kas Laci (Operasional)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (_kasKeluarRows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Tidak ada catatan pengeluaran kas laci pada periode ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(1.4),
                2: FlexColumnWidth(1.2),
                3: FlexColumnWidth(2.4),
                4: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Waktu', 'Nama Kasir', 'Keterangan', 'Nominal'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < _kasKeluarRows.length; i++)
                  () {
                    final r = _kasKeluarRows[i];
                    final kasir = (r['nama_kasir'] ??
                            (r['kasir'] is Map ? r['kasir']['nama'] : null) ??
                            '-')
                        .toString();
                    return TableRow(
                      decoration: BoxDecoration(
                        color:
                            i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell(_fmtDt(
                            (r['waktu'] ?? r['created_at'])?.toString())),
                        _docCell(kasir),
                        _docCell('${r['keterangan'] ?? r['deskripsi'] ?? '-'}'),
                        _docCell(
                          _rp(_num(r['jumlah'] ?? r['nominal'])),
                          align: TextAlign.right,
                          bold: true,
                          color: const Color(0xFFDC2626),
                        ),
                      ],
                    );
                  }(),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('Subtotal Kas Keluar', bold: true),
                    _docCell(''),
                    _docCell(''),
                    _docCell(
                      _rp(totalKasKeluar),
                      align: TextAlign.right,
                      bold: true,
                      color: const Color(0xFFDC2626),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 18),

          const Text(
            '3. Rincian Belanja / Restock Bahan Baku',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (_restockRows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Tidak ada catatan pembelian / restock bahan baku pada periode ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(1.3),
                2: FlexColumnWidth(1.9),
                3: FlexColumnWidth(1.1),
                4: FlexColumnWidth(1.4),
                5: FlexColumnWidth(1.3),
              },
              children: [
                _headerRow(
                  ['No', 'Waktu', 'Bahan Baku', 'Jumlah', 'Supplier', 'Biaya'],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.left,
                    TextAlign.right,
                    TextAlign.left,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < _restockRows.length; i++)
                  () {
                    final r = _restockRows[i];
                    final nama = (r['bahan_baku'] is Map
                                ? r['bahan_baku']['nama_bahan_baku']
                                : r['nama_bahan_baku'])
                            ?.toString() ??
                        'Bahan Baku';
                    final sat = (r['satuan'] ??
                            (r['bahan_baku'] is Map
                                ? r['bahan_baku']['satuan']
                                : ''))
                        .toString();
                    final qty = _num(r['jumlah']);
                    final biaya = _num(r['total_harga'] ?? r['harga_beli']);
                    return TableRow(
                      decoration: BoxDecoration(
                        color:
                            i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell(_fmtDt(
                            (r['created_at'] ?? r['tanggal'])?.toString())),
                        _docCell(nama, bold: true),
                        _docCell('${_qty(qty)} $sat', align: TextAlign.right),
                        _docCell('${r['supplier'] ?? '-'}', color: _docMuted),
                        _docCell(
                          _rp(biaya),
                          align: TextAlign.right,
                          bold: true,
                        ),
                      ],
                    );
                  }(),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('Subtotal Belanja Stok', bold: true),
                    _docCell(''),
                    _docCell(''),
                    _docCell(''),
                    _docCell(
                      _rp(totalRestock),
                      align: TextAlign.right,
                      bold: true,
                    ),
                  ],
                ),
              ],
            ),

          const SizedBox(height: 32),
          _DocSignatureBlock(
            ownerName: widget.ownerName,
            locationDate: widget.locationDate,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 5. PRATINJAU A4: LAPORAN METODE PEMBAYARAN
// ============================================================

class LaporanMetodeBayarA4PreviewPage extends StatefulWidget {
  const LaporanMetodeBayarA4PreviewPage({
    super.key,
    required this.dariTanggal,
    required this.sampaiTanggal,
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.locationDate,
  });

  final DateTime dariTanggal;
  final DateTime sampaiTanggal;
  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final String locationDate;

  @override
  State<LaporanMetodeBayarA4PreviewPage> createState() =>
      _LaporanMetodeBayarA4PreviewPageState();
}

class _LaporanMetodeBayarA4PreviewPageState
    extends State<LaporanMetodeBayarA4PreviewPage> {
  bool _loading = true;
  String? _error;
  bool _exportingPdf = false;
  bool _exportingExcel = false;
  List<PaymentMethodSummaryRow> _methods = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get(
        'laporan',
        query: {
          'dari_tanggal': _iso(widget.dariTanggal),
          'sampai_tanggal': _iso(widget.sampaiTanggal),
          'status_bayar': 'lunas',
        },
      );
      final data = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : <String, dynamic>{};
      final parsed = LaporanMetodeBayarExport.aggregateFromLaporanData(data);
      if (!mounted) return;
      setState(() {
        _methods = parsed;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    setState(() => _exportingPdf = true);
    try {
      await LaporanMetodeBayarExport.exportPdf(
        methods: _methods,
        labelPeriode: widget.periodText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF Laporan Metode Pembayaran berhasil diunduh'),
            backgroundColor: Color(0xFF0B2540),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _downloadExcel() async {
    setState(() => _exportingExcel = true);
    try {
      await LaporanMetodeBayarExport.exportExcel(
        methods: _methods,
        labelPeriode: widget.periodText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Excel Laporan Metode Pembayaran berhasil diunduh'),
            backgroundColor: Color(0xFF0B2540),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      backgroundColor: _docPageBg,
      appBar: _buildDocAppBar(
        title: 'Pratinjau Laporan Metode Pembayaran',
        isPhone: isPhone,
        exportingPdf: _exportingPdf,
        exportingExcel: _exportingExcel,
        onPdf: (_loading || _error != null || _exportingPdf)
            ? null
            : _downloadPdf,
        onExcel: (_loading || _error != null || _exportingExcel)
            ? null
            : _downloadExcel,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _docNavy))
          : _error != null
              ? _DocErrorView(message: _error!, onRetry: _load)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pad = constraints.maxWidth < 600 ? 12.0 : 24.0;
                    final availableW =
                        (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: Center(
                        child: Container(
                          width: availableW,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: _docShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: availableW < 540
                              ? SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: 680,
                                    child: _buildDocumentBody(),
                                  ),
                                )
                              : _buildDocumentBody(),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildDocumentBody() {
    final totalTrx =
        _methods.fold<int>(0, (s, m) => s + m.transactionCount);
    final totalOmzet =
        _methods.fold<double>(0, (s, m) => s + m.totalNominal);
    final totalTunai = _methods
        .where((m) => m.isCash)
        .fold<double>(0, (s, m) => s + m.totalNominal);
    final totalNonTunai = totalOmzet - totalTunai;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocKopSurat(
            storeName: widget.storeName,
            address: widget.address,
            contactLine: widget.contactLine,
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _docNavy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN METODE PEMBAYARAN CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _docNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${widget.periodText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _docMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            '1. Ringkasan Kanal Pembayaran (Tunai vs Non-Tunai)',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _docBorder, width: 0.9),
            columnWidths: const {
              0: FlexColumnWidth(2.4),
              1: FlexColumnWidth(1.5),
            },
            children: [
              _headerRow(
                ['Komponen Pembayaran', 'Nilai / Total'],
                [TextAlign.left, TextAlign.right],
              ),
              _kvRow('Total Transaksi Lunas', '$totalTrx Transaksi'),
              _kvRow(
                'Pembayaran Tunai (Cash)',
                _rp(totalTunai),
                shaded: true,
                boldValue: true,
                valueColor: const Color(0xFF0F9D75),
              ),
              _kvRow(
                'Pembayaran Non-Tunai (QRIS / Transfer)',
                _rp(totalNonTunai),
                boldValue: true,
                valueColor: const Color(0xFF0B6285),
              ),
              _kvRow(
                'Total Omzet Masuk',
                _rp(totalOmzet),
                shaded: true,
                boldValue: true,
              ),
            ],
          ),
          const SizedBox(height: 18),

          const Text(
            '2. Rincian Per Metode Pembayaran',
            style: TextStyle(
              color: _docNavy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (_methods.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Belum ada transaksi pembayaran lunas pada periode ini.',
                style: TextStyle(color: _docMuted, fontSize: 11),
              ),
            )
          else
            Table(
              border: TableBorder.all(color: _docBorder, width: 0.9),
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.0),
                2: FlexColumnWidth(1.2),
                3: FixedColumnWidth(72),
                4: FixedColumnWidth(72),
                5: FlexColumnWidth(1.4),
              },
              children: [
                _headerRow(
                  [
                    'No',
                    'Metode Pembayaran',
                    'Kategori',
                    'Transaksi',
                    'Porsi',
                    'Total Nominal',
                  ],
                  [
                    TextAlign.center,
                    TextAlign.left,
                    TextAlign.center,
                    TextAlign.right,
                    TextAlign.right,
                    TextAlign.right,
                  ],
                ),
                for (var i = 0; i < _methods.length; i++)
                  () {
                    final m = _methods[i];
                    final pct = totalOmzet > 0
                        ? '${((m.totalNominal / totalOmzet) * 100).toStringAsFixed(1)}%'
                        : '0.0%';
                    return TableRow(
                      decoration: BoxDecoration(
                        color:
                            i.isOdd ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        _docCell('${i + 1}', align: TextAlign.center),
                        _docCell(m.metode, bold: true),
                        _docCell(
                          m.isCash ? 'Tunai' : 'Non-Tunai',
                          align: TextAlign.center,
                          color: m.isCash
                              ? const Color(0xFF0F9D75)
                              : const Color(0xFF0B6285),
                        ),
                        _docCell(
                          '${m.transactionCount}x',
                          align: TextAlign.right,
                        ),
                        _docCell(pct, align: TextAlign.right, color: _docMuted),
                        _docCell(
                          _rp(m.totalNominal),
                          align: TextAlign.right,
                          bold: true,
                        ),
                      ],
                    );
                  }(),
                TableRow(
                  decoration: const BoxDecoration(color: _docSubBg),
                  children: [
                    _docCell(''),
                    _docCell('TOTAL KESELURUHAN', bold: true),
                    _docCell(''),
                    _docCell(
                      '${totalTrx}x',
                      align: TextAlign.right,
                      bold: true,
                    ),
                    _docCell('100%', align: TextAlign.right, bold: true),
                    _docCell(
                      _rp(totalOmzet),
                      align: TextAlign.right,
                      bold: true,
                    ),
                  ],
                ),
              ],
            ),

          const SizedBox(height: 32),
          _DocSignatureBlock(
            ownerName: widget.ownerName,
            locationDate: widget.locationDate,
          ),
        ],
      ),
    );
  }
}
