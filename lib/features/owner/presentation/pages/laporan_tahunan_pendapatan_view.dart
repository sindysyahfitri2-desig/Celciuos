import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:kasir_celcious_coffe/features/reports/application/annual_revenue_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';

export 'package:kasir_celcious_coffe/features/reports/application/annual_revenue_export.dart'
    show
        MonthlyRevenueSummary,
        AnnualRevenueSnapshot,
        AnnualRevenueService,
        AnnualRevenueExport;

/// Widget Kartu Grafik Pendapatan Tahunan (Jan–Des) + Ringkasan Pendapatan Bersih.
/// Dapat dipakai langsung di Dashboard Owner maupun di Halaman Laporan Tahunan.
class AnnualRevenueChartPanel extends StatefulWidget {
  const AnnualRevenueChartPanel({
    super.key,
    this.initialYear,
    this.showMonthlyTable = false,
    this.showExportButtons,
    this.title = 'GRAFIK & LAPORAN PENDAPATAN TAHUNAN',
  });

  final int? initialYear;
  final bool showMonthlyTable;
  final bool? showExportButtons;
  final String title;

  @override
  State<AnnualRevenueChartPanel> createState() =>
      _AnnualRevenueChartPanelState();
}

class _AnnualRevenueChartPanelState extends State<AnnualRevenueChartPanel> {
  static const _navy = Color(0xFF0A4D68);
  static const _blue = Color(0xFF0B6285);
  static const _emerald = Color(0xFF159B76);
  static const _coral = Color(0xFFDC4C5B);
  static const _muted = Color(0xFF6B8194);

  late int _selectedYear;
  bool _loading = true;
  bool _exportingPdf = false;
  bool _exportingExcel = false;
  AnnualRevenueSnapshot? _snapshot;
  int? _selectedMonthIndex;

  bool get _canExport => widget.showExportButtons ?? widget.showMonthlyTable;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialYear ?? DateTime.now().year;
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final snap = await AnnualRevenueService.fetchYear(_selectedYear);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _exportPdf() async {
    final snap = _snapshot;
    if (snap == null || _exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      await AnnualRevenueExport.exportPdf(snap);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'PDF Laporan Tahunan ${snap.year} berhasil diekspor.',
          ),
          backgroundColor: _emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal ekspor PDF: $e'),
          backgroundColor: _coral,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Excel Laporan Tahunan ${snap.year} berhasil diekspor.',
          ),
          backgroundColor: _emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal ekspor Excel: $e'),
          backgroundColor: _coral,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  String _rp(num v) => CelciousReportExport.formatRupiah(v);

  String _shortRp(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}jt';
    if (v >= 1000) return '${(v / 1000).round()}rb';
    return v.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final nowYear = DateTime.now().year;
    final years = [nowYear, nowYear - 1, nowYear - 2];
    final snap = _snapshot;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + pemilih tahun
          Row(
            children: [
              Container(
                width: 4,
                height: 22,
                decoration: BoxDecoration(
                  color: _blue,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Ringkasan pendapatan, pengeluaran, & jumlah transaksi per bulan ($_selectedYear)',
                      style: const TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _navy.withValues(alpha: 0.15)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedYear,
                    isDense: true,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                    items: years
                        .map(
                          (y) => DropdownMenuItem<int>(
                            value: y,
                            child: Text('Tahun $y'),
                          ),
                        )
                        .toList(),
                    onChanged: (y) {
                      if (y == null || y == _selectedYear) return;
                      setState(() {
                        _selectedYear = y;
                        _selectedMonthIndex = null;
                      });
                      _load();
                    },
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Muat ulang grafik tahunan',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded, color: _navy, size: 20),
              ),
            ],
          ),
          if (_canExport && snap != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: (_loading || _exportingPdf) ? null : _exportPdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B2540),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _exportingPdf
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded, size: 17),
                  label: Text(
                    _exportingPdf ? 'Menyiapkan PDF...' : 'Unduh PDF',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed:
                      (_loading || _exportingExcel) ? null : _exportExcel,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _emerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _exportingExcel
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.table_view_rounded, size: 17),
                  label: Text(
                    _exportingExcel ? 'Menyiapkan Excel...' : 'Unduh Excel',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          if (_loading && snap == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: _navy)),
            )
          else if (snap != null) ...[
            // 4 Kartu KPI Pendapatan Tahunan
            LayoutBuilder(
              builder: (context, box) {
                final isNarrow = box.maxWidth < 640;
                final cards = [
                  _kpiTile(
                    label: 'Pendapatan (Omzet)',
                    value: _rp(snap.totalRevenue),
                    sub: 'Tunai ${_rp(snap.totalCash)} • Non-Tunai ${_rp(snap.totalNonCash)}',
                    color: _navy,
                    icon: Icons.payments_outlined,
                  ),
                  _kpiTile(
                    label: 'Pengeluaran Kas',
                    value: _rp(snap.totalExpense),
                    sub: 'Total mutasi keluar kas laci',
                    color: _coral,
                    icon: Icons.trending_down_rounded,
                  ),
                  _kpiTile(
                    label: 'Pendapatan Bersih',
                    value: _rp(snap.totalNetIncome),
                    sub: 'Omzet dikurangi pengeluaran kas',
                    color: _emerald,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                  _kpiTile(
                    label: 'Total Transaksi $_selectedYear',
                    value: '${snap.totalTransactions} Trx',
                    sub: 'Rata-rata ${(snap.totalTransactions / 12).toStringAsFixed(1)} trx/bln',
                    color: _blue,
                    icon: Icons.receipt_long_rounded,
                  ),
                ];

                if (isNarrow) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[1]),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: cards[i]),
                    ],
                  ],
                );
              },
            ),

            const SizedBox(height: 18),

            // Legenda Grafik
            Row(
              children: [
                _legendDot(_navy, 'Pendapatan (Omzet)'),
                const SizedBox(width: 14),
                _legendDot(_coral.withValues(alpha: 0.75), 'Pengeluaran'),
                const Spacer(),
                if (_selectedMonthIndex != null)
                  Text(
                    'Dipilih: ${AnnualRevenueService.fullMonth(_selectedMonthIndex! + 1)} $_selectedYear',
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Grafik Batang 12 Bulan (Jan - Des)
            _buildMonthlyBarChart(snap),

            // Detail bulan yang diklik
            if (_selectedMonthIndex != null) ...[
              const SizedBox(height: 12),
              _selectedMonthDetail(snap.months[_selectedMonthIndex!]),
            ],

            // Tabel Rekap Bulanan (khusus halaman Laporan Tahunan)
            if (widget.showMonthlyTable) ...[
              const SizedBox(height: 22),
              const Text(
                'TABEL REKAP PENDAPATAN BULANAN',
                style: TextStyle(
                  color: _navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 10),
              _buildMonthlyTable(snap),
            ],
          ],
        ],
      ),
    );
  }

  Widget _kpiTile({
    required String label,
    required String value,
    required String sub,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: _muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyBarChart(AnnualRevenueSnapshot snap) {
    final maxVal = snap.months.fold<double>(
      0,
      (m, item) => math.max(m, math.max(item.revenue, item.expense)),
    );
    final safeMax = maxVal > 0 ? maxVal : 1.0;

    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Sumbu Y ringkas
                SizedBox(
                  width: 44,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _shortRp(maxVal),
                        style: const TextStyle(color: _muted, fontSize: 9.5),
                      ),
                      Text(
                        _shortRp(maxVal / 2),
                        style: const TextStyle(color: _muted, fontSize: 9.5),
                      ),
                      const Text(
                        '0',
                        style: TextStyle(color: _muted, fontSize: 9.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < snap.months.length; i++)
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _selectedMonthIndex =
                                  _selectedMonthIndex == i ? null : i;
                            }),
                            child: Tooltip(
                              message:
                                  '${AnnualRevenueService.fullMonth(i + 1)} $_selectedYear\n'
                                  'Omzet: ${_rp(snap.months[i].revenue)}\n'
                                  'Pengeluaran: ${_rp(snap.months[i].expense)}\n'
                                  'Transaksi: ${snap.months[i].transactionCount}',
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  color: _selectedMonthIndex == i
                                      ? _navy.withValues(alpha: 0.08)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: LayoutBuilder(
                                  builder: (ctx, c) {
                                    final maxBarH = math.max(12.0, c.maxHeight - 8);
                                    final revH = snap.months[i].revenue > 0
                                        ? math.max(
                                            4.0,
                                            (snap.months[i].revenue / safeMax) *
                                                maxBarH,
                                          )
                                        : 2.0;
                                    final expH = snap.months[i].expense > 0
                                        ? math.max(
                                            4.0,
                                            (snap.months[i].expense / safeMax) *
                                                maxBarH,
                                          )
                                        : 0.0;
                                    return Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Flexible(
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 300),
                                            width: 14,
                                            height: revH,
                                            decoration: BoxDecoration(
                                              color: _selectedMonthIndex == i
                                                  ? _emerald
                                                  : _navy,
                                              borderRadius: const BorderRadius.vertical(
                                                top: Radius.circular(4),
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (expH > 0) ...[
                                          const SizedBox(width: 2),
                                          Flexible(
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 300),
                                              width: 8,
                                              height: expH,
                                              decoration: BoxDecoration(
                                                color: _coral.withValues(alpha: 0.75),
                                                borderRadius: const BorderRadius.vertical(
                                                  top: Radius.circular(3),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 50),
              Expanded(
                child: Row(
                  children: [
                    for (var i = 0; i < 12; i++)
                      Expanded(
                        child: Text(
                          AnnualRevenueService.shortMonth(i + 1),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _selectedMonthIndex == i ? _navy : _muted,
                            fontSize: 10,
                            fontWeight: _selectedMonthIndex == i
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selectedMonthDetail(MonthlyRevenueSummary m) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _navy.withValues(alpha: 0.2)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 6,
        children: [
          Text(
            '${AnnualRevenueService.fullMonth(m.month)} $_selectedYear:',
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          Text(
            '${m.transactionCount} Transaksi',
            style: const TextStyle(
              color: _blue,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            'Pendapatan: ${_rp(m.revenue)}',
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            'Pengeluaran: ${_rp(m.expense)}',
            style: const TextStyle(
              color: _coral,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            'Bersih: ${_rp(m.netIncome)}',
            style: const TextStyle(
              color: _emerald,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyTable(AnnualRevenueSnapshot snap) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 640),
        child: Table(
          border: TableBorder.all(color: const Color(0xFFCBD5E1), width: 0.9),
          columnWidths: const {
            0: FlexColumnWidth(1.4),
            1: FixedColumnWidth(90),
            2: FlexColumnWidth(1.5),
            3: FlexColumnWidth(1.4),
            4: FlexColumnWidth(1.5),
          },
          children: [
            TableRow(
              decoration: const BoxDecoration(color: _navy),
              children: [
                _th('Bulan'),
                _th('Transaksi', align: TextAlign.center),
                _th('Pendapatan (Omzet)', align: TextAlign.right),
                _th('Pengeluaran Kas', align: TextAlign.right),
                _th('Pendapatan Bersih', align: TextAlign.right),
              ],
            ),
            for (final m in snap.months)
              TableRow(
                decoration: BoxDecoration(
                  color: m.month.isEven
                      ? const Color(0xFFF8FAFC)
                      : Colors.white,
                ),
                children: [
                  _td(AnnualRevenueService.fullMonth(m.month), bold: true),
                  _td('${m.transactionCount}', align: TextAlign.center),
                  _td(_rp(m.revenue), align: TextAlign.right),
                  _td(_rp(m.expense), align: TextAlign.right),
                  _td(
                    _rp(m.netIncome),
                    align: TextAlign.right,
                    bold: true,
                    color: m.netIncome >= 0 ? _emerald : _coral,
                  ),
                ],
              ),
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFE6EEF5)),
              children: [
                _td('TOTAL TAHUN $_selectedYear', bold: true, color: _navy),
                _td(
                  '${snap.totalTransactions} Trx',
                  align: TextAlign.center,
                  bold: true,
                  color: _navy,
                ),
                _td(
                  _rp(snap.totalRevenue),
                  align: TextAlign.right,
                  bold: true,
                  color: _navy,
                ),
                _td(
                  _rp(snap.totalExpense),
                  align: TextAlign.right,
                  bold: true,
                  color: _coral,
                ),
                _td(
                  _rp(snap.totalNetIncome),
                  align: TextAlign.right,
                  bold: true,
                  color: _emerald,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _th(String text, {TextAlign align = TextAlign.left}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _td(
    String text, {
    TextAlign align = TextAlign.left,
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          color: color ?? const Color(0xFF1E293B),
          fontSize: 11.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
