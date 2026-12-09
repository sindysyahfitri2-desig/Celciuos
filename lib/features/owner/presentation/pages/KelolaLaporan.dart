import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:kasir_celcious_coffe/data/api_service.dart';
import 'package:kasir_celcious_coffe/features/owner/presentation/pages/laporan_dokumen_preview_pages.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/report_service.dart';
import 'package:kasir_celcious_coffe/ui/widgets/app_branding_logo.dart';

// ============================================================
// KONSTANTA DESAIN
// ============================================================

const Color _navy = Color(0xFF0B2540);
const Color _navyBar = Color(0xFF102A45);
const Color _logoBlue = Color(0xFF39648B);
const Color _pageBg = Color(0xFFDCE9F4);
const Color _muted = Color(0xFF64788B);
const Color _tableBorder = Color(0xFF8EA4B8);
const Color _subtotalBg = Color(0xFFEDF4FA);
const Color _lightBlueBtn = Color(0xFFA8CBE9);

Future<void> _saveExportFile({
  required String name,
  required Uint8List bytes,
  required String fileExtension,
  required MimeType mimeType,
}) async {
  if (kIsWeb) {
    await FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );
    return;
  }

  try {
    await FileSaver.instance.saveAs(
      name: name,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );
  } on UnimplementedError {
    await FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );
  }
}

const List<BoxShadow> _kCardShadow = [
  BoxShadow(
    color: Color(0x26082640),
    blurRadius: 14,
    offset: Offset(0, 6),
  ),
];

const List<BoxShadow> _kSoftShadow = [
  BoxShadow(
    color: Color(0x1F082640),
    blurRadius: 8,
    offset: Offset(0, 3),
  ),
];

// ============================================================
// MODEL DATA (kompatibel dengan pemanggilan sebelumnya)
// ============================================================

/// Satu baris transaksi untuk laporan.
class LaporanPreviewRow {
  const LaporanPreviewRow({
    required this.tanggal,
    required this.keterangan,
    required this.metode,
    required this.nominal,
    this.idPemesanan,
    this.jam,
    this.namaKasir,
    this.pesanan,
    this.jumlahPemesanan = 1,
  });

  final String tanggal;
  final String keterangan;
  final String metode;
  final num nominal;
  final String? idPemesanan;
  final String? jam;
  final String? namaKasir;
  final String? pesanan;
  final int jumlahPemesanan;
}

/// Item baris rincian pendapatan atau beban (dipertahankan untuk kompatibilitas).
class LaporanNominalItem {
  const LaporanNominalItem({
    required this.label,
    required this.nominal,
  });

  final String label;
  final num nominal;
}

/// Data transaksi & keuangan yang ditampilkan pada pratinjau dan dokumen.
class LaporanPreviewData {
  const LaporanPreviewData({
    this.totalOmzet,
    this.totalTunai,
    this.totalNonTunai,
    this.totalTransaksi,
    this.rows = const [],
    this.drawerRows = const [],
    this.openingCash = 0,
    this.currentCash = 0,
    this.pendapatanItems = const [],
    this.bebanItems = const [],
    this.pajakPersen = 0,
    this.pajakNominal,
    this.namaKasir = 'Kasir',
    this.namaKasirSiang,
    this.namaKasirMalam,
    this.namaOwner = kCelciousDefaultOwner,
    this.alamatToko = kCelciousAddress,
    this.kontakToko = kCelciousContact,
    this.noDokumen,
    this.sysId,
    this.periodeDari,
    this.periodeSampai,
  });

  final num? totalOmzet;
  final num? totalTunai;
  final num? totalNonTunai;
  final int? totalTransaksi;

  final List<LaporanPreviewRow> rows;
  final List<Map<String, String>> drawerRows;
  final num openingCash;
  final num currentCash;
  final List<LaporanNominalItem> pendapatanItems;
  final List<LaporanNominalItem> bebanItems;
  final double pajakPersen;
  final num? pajakNominal;
  final String namaKasir;
  final String? namaKasirSiang;
  final String? namaKasirMalam;
  final String namaOwner;
  final String alamatToko;
  final String kontakToko;
  final String? noDokumen;
  final String? sysId;
  final DateTime? periodeDari;
  final DateTime? periodeSampai;
}

/// Alias agar pemanggilan lama yang memakai `ComputedFinancialReport` tetap valid.
typedef ComputedFinancialReport = CelciousTransactionReportData;

String _safeFileName(String judul, String periode) {
  final s = '${judul}_$periode'
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  return s.isEmpty ? 'Laporan_Transaksi_Celcious_Coffee' : s;
}

String _extractJamText(LaporanPreviewRow row) {
  final rawJam = (row.jam ?? '').trim();
  if (rawJam.isNotEmpty && rawJam != '-' && rawJam != '--:--') {
    return rawJam;
  }
  final parsed = DateTime.tryParse(row.tanggal)?.toLocal();
  if (parsed != null) {
    return '${parsed.hour.toString().padLeft(2, '0')}:'
        '${parsed.minute.toString().padLeft(2, '0')}';
  }
  final m = RegExp(r'(\d{1,2}[:.]\d{2})').firstMatch(row.tanggal);
  if (m != null) return m.group(1)!.replaceAll('.', ':');
  return '-';
}

String _extractIdPemesanan(LaporanPreviewRow row) {
  final id = (row.idPemesanan ?? '').trim();
  if (id.isNotEmpty) return id;
  final ket = row.keterangan.trim();
  if (ket.contains(' - ')) {
    final left = ket.split(' - ').first.trim();
    if (left.isNotEmpty) return left;
  }
  return ket.isEmpty ? '-' : ket;
}

String _extractKasir(LaporanPreviewRow row, String fallback) {
  final k = (row.namaKasir ?? '').trim();
  if (k.isNotEmpty) return k;
  final ket = row.keterangan.trim();
  if (ket.contains(' - ')) {
    final right = ket.split(' - ').last.trim();
    if (right.isNotEmpty) return right;
  }
  return fallback;
}

ComputedFinancialReport _computeReport({
  required LaporanPreviewData? data,
  required String judul,
  required String tanggalLaporan,
}) {
  final now = DateTime.now();
  final rows = data?.rows ?? const <LaporanPreviewRow>[];
  final fallbackKasir =
      (data?.namaKasir.trim().isNotEmpty == true) ? data!.namaKasir.trim() : 'Kasir';

  final siangList = <CelciousShiftTransactionRow>[];
  final malamList = <CelciousShiftTransactionRow>[];

  for (final row in rows) {
    final id = _extractIdPemesanan(row);
    final jam = _extractJamText(row);
    final kasir = _extractKasir(row, fallbackKasir);
    final qty = row.jumlahPemesanan <= 0 ? 1 : row.jumlahPemesanan;
    final pesananRaw = (row.pesanan ?? '').trim();
    final pesanan = pesananRaw.isEmpty ? '-' : pesananRaw;
    final metodeRaw = row.metode.trim();
    final metode =
        (metodeRaw.isEmpty || metodeRaw == '-') ? 'Cash' : metodeRaw;
    if (CelciousReportExport.isShiftMalam(jam: jam, tanggal: row.tanggal)) {
      malamList.add(
        CelciousShiftTransactionRow(
          no: malamList.length + 1,
          idPemesanan: id,
          jam: jam,
          namaKasir: kasir,
          jumlahPemesanan: qty,
          totalHarga: row.nominal,
          pesanan: pesanan,
          metodePembayaran: metode,
        ),
      );
    } else {
      siangList.add(
        CelciousShiftTransactionRow(
          no: siangList.length + 1,
          idPemesanan: id,
          jam: jam,
          namaKasir: kasir,
          jumlahPemesanan: qty,
          totalHarga: row.nominal,
          pesanan: pesanan,
          metodePembayaran: metode,
        ),
      );
    }
  }

  final totalSiang = siangList.fold<num>(0, (s, e) => s + e.totalHarga);
  final totalMalam = malamList.fold<num>(0, (s, e) => s + e.totalHarga);

  final periodDateText = tanggalLaporan.trim().isEmpty
      ? CelciousReportExport.formatTanggalIndonesia(now)
      : tanggalLaporan.trim();

  final cleanedTitle = judul.trim();
  final reportTitle = cleanedTitle.isEmpty ||
          cleanedTitle.toLowerCase().contains('laba rugi')
      ? 'LAPORAN TRANSAKSI CELCIOUS COFFEE'
      : cleanedTitle.toUpperCase();

  return CelciousTransactionReportData(
    storeName: kCelciousStoreName,
    address: (data?.alamatToko.trim().isNotEmpty == true)
        ? data!.alamatToko.trim()
        : kCelciousAddress,
    contactLine: (data?.kontakToko.trim().isNotEmpty == true)
        ? data!.kontakToko.trim()
        : kCelciousContact,
    reportTitle: reportTitle,
    periodDateText: periodDateText,
    siangRows: siangList,
    malamRows: malamList,
    totalSiang: totalSiang,
    totalMalam: totalMalam,
    kasirSiang: CelciousReportExport.resolveCashierName(
      siangList.map((e) => e.namaKasir),
      explicit: data?.namaKasirSiang,
      fallback: kCelciousDefaultKasirSiang,
    ),
    kasirMalam: CelciousReportExport.resolveCashierName(
      malamList.map((e) => e.namaKasir),
      explicit: data?.namaKasirMalam,
      fallback: kCelciousDefaultKasirMalam,
    ),
    ownerName: CelciousReportExport.resolveOwnerName(data?.namaOwner),
    locationDate: 'Langkat, $periodDateText',
  );
}

CelciousCashDrawerReportData _computeCashDrawerReport({
  required LaporanPreviewData? data,
  required String tanggalLaporan,
}) {
  final now = DateTime.now();
  final periodDateText = tanggalLaporan.trim().isEmpty
      ? CelciousReportExport.formatTanggalIndonesia(now)
      : tanggalLaporan.trim();

  final base = CelciousReportExport.buildCashDrawerDataFromMaps(
    rows: data?.drawerRows ?? const <Map<String, String>>[],
    periodDateText: periodDateText,
    openingCash: data?.openingCash ?? 0,
    currentCash: data?.currentCash ?? 0,
    ownerName: data?.namaOwner,
  );

  return CelciousCashDrawerReportData(
    storeName: kCelciousStoreName,
    address: (data?.alamatToko.trim().isNotEmpty == true)
        ? data!.alamatToko.trim()
        : kCelciousAddress,
    contactLine: (data?.kontakToko.trim().isNotEmpty == true)
        ? data!.kontakToko.trim()
        : kCelciousContact,
    reportTitle: 'LAPORAN KAS LACI CELCIOUS COFFEE',
    periodDateText: periodDateText,
    openingCash: base.openingCash,
    currentCash: base.currentCash,
    siangRows: base.siangRows,
    malamRows: base.malamRows,
    totalSiang: base.totalSiang,
    totalMalam: base.totalMalam,
    kasirSiang: CelciousReportExport.resolveCashierName(
      base.siangRows.map((e) => e.namaKasir),
      explicit: data?.namaKasirSiang,
      fallback: kCelciousDefaultKasirSiang,
    ),
    kasirMalam: CelciousReportExport.resolveCashierName(
      base.malamRows.map((e) => e.namaKasir),
      explicit: data?.namaKasirMalam,
      fallback: kCelciousDefaultKasirMalam,
    ),
    ownerName: base.ownerName,
    locationDate: 'Langkat, $periodDateText',
    allRows: base.allRows,
    totalPemasukan: base.totalPemasukan,
    totalPengeluaran: base.totalPengeluaran,
    saldoAkhir: base.saldoAkhir,
  );
}

// ============================================================
// HALAMAN KELOLA LAPORAN (ADMIN / OWNER)
// ============================================================

class KelolaLaporanContent extends StatefulWidget {
  const KelolaLaporanContent({
    super.key,
    this.onDownload,
    this.previewData,
    this.judulLaporan = 'LAPORAN TRANSAKSI CELCIOUS COFFEE',
    this.tanggalLaporan = '',
    this.showSingleDatePicker = true,
    this.isAnnualMode = false,
    this.annualOnly = false,
  });

  final VoidCallback? onDownload;
  final LaporanPreviewData? previewData;
  final String judulLaporan;
  final String tanggalLaporan;
  final bool showSingleDatePicker;
  final bool isAnnualMode;
  final bool annualOnly;

  @override
  State<KelolaLaporanContent> createState() => _KelolaLaporanContentState();
}

class _KelolaLaporanContentState extends State<KelolaLaporanContent> {
  final TextEditingController _searchController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _userPickedDate = false;
  bool _loadingRemote = false;
  List<LaporanPreviewRow>? _remoteRows;
  List<Map<String, String>>? _remoteDrawerRows;
  num _remoteOpeningCash = 0;
  num _remoteCurrentCash = 0;

  @override
  void initState() {
    super.initState();
    // Jika parent sudah mengirim previewData live (misal dari _OwnerLaporanLivePage),
    // gunakan data tersebut terlebih dahulu; hanya fetch mandiri bila belum dikirim parent.
    if (widget.previewData == null) {
      _syncFromBackend();
    }
  }

  @override
  void didUpdateWidget(covariant KelolaLaporanContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.previewData != oldWidget.previewData ||
        widget.tanggalLaporan != oldWidget.tanggalLaporan) {
      _userPickedDate = false;
      _remoteRows = null;
      _remoteDrawerRows = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _syncFromBackend() async {
    try {
      final token = await ApiService.getToken();
      if (token == null || token.trim().isEmpty) return;
      if (mounted) setState(() => _loadingRemote = true);
      final dayStart = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      );
      final snapshot = await ReportService.fetch(
        dari: dayStart,
        sampai: dayStart,
        cashierFallback: 'Kasir',
      );
      final fetched = snapshot.transactionRows
          .where((t) => (t['status'] ?? '').toLowerCase() == 'lunas')
          .map((t) {
            final nominal = CelciousReportExport.parseNominal(t['total']);
            final qty = int.tryParse(t['jumlah'] ?? '1') ?? 1;
            final id = t['id'] ?? '-';
            final kasir = t['kasir'] ?? 'Kasir';
            return LaporanPreviewRow(
              tanggal: t['tanggal'] ?? '',
              jam: t['jam'] ?? '-',
              idPemesanan: id,
              namaKasir: kasir,
              pesanan: t['pesanan'],
              jumlahPemesanan: qty <= 0 ? 1 : qty,
              keterangan: '$id - $kasir',
              metode: t['pembayaran'] ?? '-',
              nominal: nominal,
            );
          })
          .toList();
      if (mounted) {
        setState(() {
          _remoteRows = fetched;
          _remoteDrawerRows = snapshot.drawerRows;
          _remoteOpeningCash = snapshot.openingCash;
          _remoteCurrentCash = snapshot.currentCash;
          _loadingRemote = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRemote = false);
    }
  }

  String get _activeTanggalText {
    if (!_userPickedDate && widget.tanggalLaporan.trim().isNotEmpty) {
      return widget.tanggalLaporan.trim();
    }
    return CelciousReportExport.formatTanggalIndonesia(_selectedDate);
  }

  LaporanPreviewData? get _effectivePreviewData {
    if (!_userPickedDate && widget.previewData != null) {
      return widget.previewData;
    }
    if (_remoteRows == null) return widget.previewData;
    final base = widget.previewData;
    return LaporanPreviewData(
      rows: _remoteRows!,
      drawerRows: _remoteDrawerRows ?? base?.drawerRows ?? const [],
      openingCash: _remoteOpeningCash,
      currentCash: _remoteCurrentCash,
      namaKasir: base?.namaKasir ?? 'Kasir',
      namaKasirSiang: base?.namaKasirSiang,
      namaKasirMalam: base?.namaKasirMalam,
      namaOwner: base?.namaOwner ?? kCelciousDefaultOwner,
      alamatToko: base?.alamatToko ?? kCelciousAddress,
      kontakToko: base?.kontakToko ?? kCelciousContact,
      noDokumen: base?.noDokumen,
      sysId: base?.sysId,
    );
  }

  ComputedFinancialReport get _report => _computeReport(
    data: _effectivePreviewData,
    judul: widget.judulLaporan,
    tanggalLaporan: _activeTanggalText,
  );

  CelciousCashDrawerReportData get _cashDrawerReport =>
      _computeCashDrawerReport(
        data: _effectivePreviewData,
        tanggalLaporan: _activeTanggalText,
      );

  bool get _showOnlyAnnualCard => widget.annualOnly && !_userPickedDate;

  bool get _isTransaksiMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    final r = _report;
    return r.reportTitle.toLowerCase().contains(keyword) ||
        r.periodDateText.toLowerCase().contains(keyword) ||
        r.kasirSiang.toLowerCase().contains(keyword) ||
        r.kasirMalam.toLowerCase().contains(keyword) ||
        'transaksi'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isKasLaciMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    final r = _cashDrawerReport;
    return r.reportTitle.toLowerCase().contains(keyword) ||
        r.periodDateText.toLowerCase().contains(keyword) ||
        r.kasirSiang.toLowerCase().contains(keyword) ||
        r.kasirMalam.toLowerCase().contains(keyword) ||
        'kas laci'.contains(keyword) ||
        'laci'.contains(keyword) ||
        'pengeluaran'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isStokMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    return 'laporan manajemen stok persediaan bahan baku kontrol minimum waste'
            .contains(keyword) ||
        _activeTanggalText.toLowerCase().contains(keyword) ||
        'stok'.contains(keyword) ||
        'waste'.contains(keyword) ||
        'bahan'.contains(keyword) ||
        'persediaan'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isProdukMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    return 'laporan penjualan produk best seller slow moving analisis laba hpp'
            .contains(keyword) ||
        _activeTanggalText.toLowerCase().contains(keyword) ||
        'produk'.contains(keyword) ||
        'menu'.contains(keyword) ||
        'best seller'.contains(keyword) ||
        'terlaris'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isTahunanMatch {
    // Laporan Tahunan hanya muncul saat filter Tahunan atau Semua Periode aktif (bukan di Hari Ini / Bulan Ini).
    if (!widget.isAnnualMode || _userPickedDate) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    return 'laporan tahunan grafik pendapatan omzet laba bersih'
            .contains(keyword) ||
        _activeTanggalText.toLowerCase().contains(keyword) ||
        'tahunan'.contains(keyword) ||
        'pendapatan'.contains(keyword) ||
        'grafik'.contains(keyword) ||
        'omzet'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isPengeluaranMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    return 'laporan pengeluaran kas keluar belanja restock bahan baku operasional'
            .contains(keyword) ||
        _activeTanggalText.toLowerCase().contains(keyword) ||
        'pengeluaran'.contains(keyword) ||
        'keluar'.contains(keyword) ||
        'restock'.contains(keyword) ||
        'belanja'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  bool get _isMetodeBayarMatch {
    if (_showOnlyAnnualCard) return false;
    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return true;
    return 'laporan metode pembayaran bayar tunai cash qris transfer non tunai'
            .contains(keyword) ||
        _activeTanggalText.toLowerCase().contains(keyword) ||
        'metode'.contains(keyword) ||
        'bayar'.contains(keyword) ||
        'pembayaran'.contains(keyword) ||
        'tunai'.contains(keyword) ||
        'qris'.contains(keyword) ||
        'celcious'.contains(keyword);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
      _userPickedDate = true;
      _remoteRows = null;
      _remoteDrawerRows = null;
    });
    await _syncFromBackend();
  }

  void _openPreview() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanDocumentPreviewPage(
          report: _report,
          judul: _report.reportTitle,
          onExported: widget.onDownload,
        ),
      ),
    );
  }

  void _openCashDrawerPreview() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanKasLaciPreviewPage(
          report: _cashDrawerReport,
          judul: _cashDrawerReport.reportTitle,
          onExported: widget.onDownload,
        ),
      ),
    );
  }

  void _openStockReportPreview() {
    final now = DateTime.now();
    final eff = _effectivePreviewData;
    final dari = _userPickedDate
        ? DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
        : (eff?.periodeDari ?? DateTime(now.year, now.month, 1));
    final sampai = _userPickedDate
        ? DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
        : (eff?.periodeSampai ?? now);
    final r = _report;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanStokA4PreviewPage(
          dariTanggal: dari,
          sampaiTanggal: sampai,
          periodText: _activeTanggalText,
          storeName: r.storeName,
          address: r.address,
          contactLine: r.contactLine,
          ownerName: r.ownerName,
          locationDate: r.locationDate,
        ),
      ),
    );
  }

  (DateTime, DateTime) _activeDateRange() {
    final now = DateTime.now();
    final eff = _effectivePreviewData;
    final dari = _userPickedDate
        ? DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
        : (eff?.periodeDari ?? DateTime(now.year, now.month, 1));
    final sampai = _userPickedDate
        ? DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
        : (eff?.periodeSampai ?? now);
    return (dari, sampai);
  }

  void _openProductReportPreview() {
    final (dari, sampai) = _activeDateRange();
    final r = _report;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanProdukA4PreviewPage(
          dariTanggal: dari,
          sampaiTanggal: sampai,
          periodText: _activeTanggalText,
          storeName: r.storeName,
          address: r.address,
          contactLine: r.contactLine,
          ownerName: r.ownerName,
          locationDate: r.locationDate,
        ),
      ),
    );
  }

  void _openExpenseReportPreview() {
    final (dari, sampai) = _activeDateRange();
    final r = _report;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanPengeluaranA4PreviewPage(
          dariTanggal: dari,
          sampaiTanggal: sampai,
          periodText: _activeTanggalText,
          storeName: r.storeName,
          address: r.address,
          contactLine: r.contactLine,
          ownerName: r.ownerName,
          locationDate: r.locationDate,
        ),
      ),
    );
  }

  void _openPaymentMethodReportPreview() {
    final (dari, sampai) = _activeDateRange();
    final r = _report;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanMetodeBayarA4PreviewPage(
          dariTanggal: dari,
          sampaiTanggal: sampai,
          periodText: _activeTanggalText,
          storeName: r.storeName,
          address: r.address,
          contactLine: r.contactLine,
          ownerName: r.ownerName,
          locationDate: r.locationDate,
        ),
      ),
    );
  }

  void _openAnnualReportPreview() {
    final eff = _effectivePreviewData;
    final initialYear =
        eff?.periodeDari?.year ?? _selectedDate.year;
    final r = _report;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaporanTahunanA4PreviewPage(
          initialYear: initialYear,
          storeName: r.storeName,
          address: r.address,
          contactLine: r.contactLine,
          ownerName: r.ownerName,
          locationDate: r.locationDate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final cashDrawerReport = _cashDrawerReport;
    final hasAnyMatch =
        _isTransaksiMatch ||
        _isKasLaciMatch ||
        _isStokMatch ||
        _isProdukMatch ||
        _isPengeluaranMatch ||
        _isMetodeBayarMatch ||
        _isTahunanMatch;

    return SizedBox.expand(
      child: ColoredBox(
        color: _pageBg,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isPhone = width < 600;
            final isTablet = width >= 600 && width < 1024;
            final pad = isPhone ? 16.0 : (isTablet ? 24.0 : 30.0);
            final cardWidth = isPhone
                ? ((width - pad * 2 - 14) / 2).clamp(150.0, 210.0)
                : isTablet
                    ? 210.0
                    : 226.0;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                pad,
                isPhone ? 18 : 26,
                pad,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isPhone)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _title(isPhone),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(child: _searchField()),
                            if (widget.showSingleDatePicker) ...[
                              const SizedBox(width: 8),
                              _datePickerButton(compact: true),
                            ],
                          ],
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        _title(isPhone),
                        const Spacer(),
                        if (widget.showSingleDatePicker) ...[
                          _datePickerButton(compact: false),
                          const SizedBox(width: 10),
                        ],
                        SizedBox(
                          width: isTablet ? 220 : 260,
                          child: _searchField(),
                        ),
                      ],
                    ),
                  if (_loadingRemote) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: const LinearProgressIndicator(
                        minHeight: 3,
                        color: _navy,
                        backgroundColor: Colors.white70,
                      ),
                    ),
                  ],
                  SizedBox(height: isPhone ? 16 : 20),
                  // Ringkasan Cepat Periode Aktif (Jumlah Transaksi Keseluruhan & Pendapatan)
                  _PeriodSummaryStrip(
                    periodeText: _activeTanggalText,
                    totalTransaksi:
                        widget.previewData?.totalTransaksi ??
                        report.totalTransaksi,
                    totalPendapatan:
                        widget.previewData?.totalOmzet ?? report.grandTotal,
                    totalTunai: widget.previewData?.totalTunai ?? 0,
                    totalNonTunai: widget.previewData?.totalNonTunai ?? 0,
                    totalPengeluaran: (widget.previewData?.bebanItems ?? const [])
                        .fold<num>(0, (s, b) => s + b.nominal),
                  ),
                  SizedBox(height: isPhone ? 16 : 20),
                  if (hasAnyMatch)
                    Wrap(
                      spacing: isPhone ? 14 : 20,
                      runSpacing: isPhone ? 14 : 20,
                      children: [
                        if (_isTransaksiMatch)
                          _ReportDocumentCard(
                            report: report,
                            cardWidth: cardWidth,
                            onTap: _openPreview,
                          ),
                        if (_isTahunanMatch)
                          _AnnualRevenueDocumentCard(
                            periodText: _activeTanggalText,
                            storeName: report.storeName,
                            address: report.address,
                            contactLine: report.contactLine,
                            ownerName: report.ownerName,
                            cardWidth: cardWidth,
                            onTap: _openAnnualReportPreview,
                          ),
                        if (_isKasLaciMatch)
                          _CashDrawerDocumentCard(
                            report: cashDrawerReport,
                            cardWidth: cardWidth,
                            onTap: _openCashDrawerPreview,
                          ),
                        if (_isStokMatch)
                          _StockReportDocumentCard(
                            periodText: _activeTanggalText,
                            storeName: report.storeName,
                            address: report.address,
                            contactLine: report.contactLine,
                            ownerName: report.ownerName,
                            cardWidth: cardWidth,
                            onTap: _openStockReportPreview,
                          ),
                        if (_isProdukMatch)
                          _ProductReportDocumentCard(
                            periodText: _activeTanggalText,
                            storeName: report.storeName,
                            address: report.address,
                            contactLine: report.contactLine,
                            ownerName: report.ownerName,
                            cardWidth: cardWidth,
                            onTap: _openProductReportPreview,
                          ),
                        if (_isPengeluaranMatch)
                          _ExpenseReportDocumentCard(
                            periodText: _activeTanggalText,
                            storeName: report.storeName,
                            address: report.address,
                            contactLine: report.contactLine,
                            ownerName: report.ownerName,
                            cardWidth: cardWidth,
                            onTap: _openExpenseReportPreview,
                          ),
                        if (_isMetodeBayarMatch)
                          _PaymentMethodReportDocumentCard(
                            periodText: _activeTanggalText,
                            storeName: report.storeName,
                            address: report.address,
                            contactLine: report.contactLine,
                            ownerName: report.ownerName,
                            cardWidth: cardWidth,
                            onTap: _openPaymentMethodReportPreview,
                          ),
                      ],
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _kSoftShadow,
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            color: _muted,
                            size: 22,
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Laporan tidak ditemukan.',
                            style: TextStyle(
                              color: _navy,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _datePickerButton({required bool compact}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: _kSoftShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today_rounded, size: 15, color: _navy),
              if (!compact) ...[
                const SizedBox(width: 8),
                Text(
                  _activeTanggalText,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(bool isPhone) {
    return Text(
      'Kelola Laporan',
      style: TextStyle(
        color: _navy,
        fontSize: isPhone ? 24 : 28,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.2,
        shadows: const [
          Shadow(
            color: Color(0x33082640),
            offset: Offset(1, 2),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: _kSoftShadow,
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 13, color: _navy),
        decoration: InputDecoration(
          hintText: 'Cari laporan...',
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF9EB0C4)),
          prefixIcon: const Icon(Icons.search_rounded, size: 18, color: _muted),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

// ============================================================
// KARTU PRATINJAU DOKUMEN (desain identik dengan isi saat diklik)
// ============================================================

class _ReportDocumentCard extends StatefulWidget {
  const _ReportDocumentCard({
    required this.report,
    required this.cardWidth,
    required this.onTap,
  });

  final ComputedFinancialReport report;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  State<_ReportDocumentCard> createState() => _ReportDocumentCardState();
}

class _ReportDocumentCardState extends State<_ReportDocumentCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        width: widget.cardWidth,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? _navy.withValues(alpha: 0.35)
                : const Color(0xFFD1DEE9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
              blurRadius: _hovered ? 18 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD9E2EC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IgnorePointer(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 660,
                            child: _FinancialReportDocument(
                              report: widget.report,
                              thumbnailPreview: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(15),
                    ),
                    border: Border(
                      top: BorderSide(color: Color(0xFFCDE0F0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: _navy,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.description_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.report.reportTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Periode ${widget.report.periodDateText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.open_in_new_rounded,
                        color: _navy,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// KOMPONEN DOKUMEN LAPORAN TRANSAKSI PER SHIFT (BERLOGO)
// ============================================================

class _FinancialReportDocument extends StatelessWidget {
  const _FinancialReportDocument({
    required this.report,
    this.thumbnailPreview = false,
  });

  final ComputedFinancialReport report;
  final bool thumbnailPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // --------------------------------------------------
          // KOP SURAT CELCIOUS COFFEE + LOGO
          // --------------------------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                      report.storeName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      report.address,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),

          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),

          // --------------------------------------------------
          // JUDUL & PERIODE LAPORAN
          // --------------------------------------------------
          Text(
            report.reportTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${report.periodDateText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 18),

          // --------------------------------------------------
          // 1. SIFT PAGI (SHIFT 1)
          // --------------------------------------------------
          _ShiftReportTable(
            title:
                '1. Sift Pagi ( Pukul 11:00 - 17:00 ) : ${report.kasirSiang}',
            rows: thumbnailPreview
                ? report.siangRows.take(5).toList()
                : report.siangRows,
            totalAmount: report.totalSiang,
            placeholderRows: thumbnailPreview ? 5 : 6,
          ),

          const SizedBox(height: 20),

          // --------------------------------------------------
          // 2. SIFT MALAM (SHIFT 2)
          // --------------------------------------------------
          _ShiftReportTable(
            title:
                '2. Sift Malam ( Pukul 18:00 - 00:00 ) : ${report.kasirMalam}',
            rows: thumbnailPreview
                ? report.malamRows.take(5).toList()
                : report.malamRows,
            totalAmount: report.totalMalam,
            placeholderRows: thumbnailPreview ? 5 : 6,
          ),

          const SizedBox(height: 18),

          // --------------------------------------------------
          // RINGKASAN TOTAL KESELURUHAN TRANSAKSI (SEMUA SHIFT)
          // --------------------------------------------------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5FB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _navy.withValues(alpha: 0.35), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RINGKASAN TOTAL KESELURUHAN TRANSAKSI',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      'Shift Pagi: ${report.siangRows.length} transaksi (${report.totalItemSiang} item)  •  '
                      'Shift Malam: ${report.malamRows.length} transaksi (${report.totalItemMalam} item)',
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Total Keseluruhan: ${report.totalTransaksi} Transaksi '
                      '(${report.totalItemKeseluruhan} Item)  |  '
                      '${CelciousReportExport.formatRupiah(report.grandTotal)}',
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // --------------------------------------------------
          // TANDA TANGAN (Owner, Kasir Siang, Kasir Malam)
          // --------------------------------------------------
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mengetahui :',
                style: TextStyle(
                  color: _navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                report.locationDate,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 52),
          Row(
            children: [
              _signatureColumn('(${report.ownerName})', 'Owner'),
              _signatureColumn('(${report.kasirSiang})', 'Kasir Pagi'),
              _signatureColumn('(${report.kasirMalam})', 'Kasir Malam'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _signatureColumn(String name, String role) {
    return Expanded(
      child: Column(
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            role,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShiftReportTable extends StatelessWidget {
  const _ShiftReportTable({
    required this.title,
    required this.rows,
    required this.totalAmount,
    this.placeholderRows = 6,
  });

  final String title;
  final List<CelciousShiftTransactionRow> rows;
  final num totalAmount;
  final int placeholderRows;

  @override
  Widget build(BuildContext context) {
    final emptyZero = rows.isEmpty && totalAmount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Table(
          border: TableBorder.all(color: _tableBorder, width: 0.9),
          columnWidths: const {
            0: FixedColumnWidth(44),
            1: FixedColumnWidth(48),
            2: FlexColumnWidth(1.5),
            3: FlexColumnWidth(2.3),
            4: FixedColumnWidth(54),
            5: FixedColumnWidth(66),
            6: FlexColumnWidth(1.6),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: const BoxDecoration(color: _navyBar),
              children: [
                for (final label in const [
                  'No',
                  'Jam',
                  'No. Struk',
                  'Pesanan',
                  'Jumlah Pesanan',
                  'Metode Pembayaran',
                  'Total Harga',
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 8,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            if (rows.isEmpty)
              for (var i = 0; i < placeholderRows; i++)
                TableRow(
                  children: [
                    for (var c = 0; c < 7; c++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Text(
                          c == 6 ? 'Rp.' : '',
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 10.2,
                          ),
                        ),
                      ),
                  ],
                )
            else
              for (final item in rows)
                TableRow(
                  children: [
                    _cell('${item.no}', align: TextAlign.center),
                    _cell(item.jam, align: TextAlign.center),
                    _cell(item.idPemesanan),
                    _cell(item.pesanan),
                    _cell('${item.jumlahPemesanan}', align: TextAlign.center),
                    _cell(item.metodePembayaran, align: TextAlign.center),
                    _cell(
                      CelciousReportExport.formatRupiah(item.totalHarga),
                      align: TextAlign.right,
                      bold: true,
                    ),
                  ],
                ),
            TableRow(
              decoration: const BoxDecoration(color: _subtotalBg),
              children: [
                _cell('Total', align: TextAlign.center, bold: true),
                const SizedBox.shrink(),
                _cell(
                  '${rows.length} Trx',
                  align: TextAlign.center,
                  bold: true,
                ),
                const SizedBox.shrink(),
                _cell(
                  '${rows.fold<int>(0, (s, r) => s + r.jumlahPemesanan)}',
                  align: TextAlign.center,
                  bold: true,
                ),
                const SizedBox.shrink(),
                _cell(
                  emptyZero
                      ? 'Rp.'
                      : CelciousReportExport.formatRupiah(totalAmount),
                  align: emptyZero ? TextAlign.left : TextAlign.right,
                  bold: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell(
    String text, {
    TextAlign align = TextAlign.left,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          color: bold ? _navy : const Color(0xFF1D3247),
          fontSize: 10.5,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

// ============================================================
// HALAMAN PRATINJAU DOKUMEN (saat kartu laporan diklik)
// ============================================================

class LaporanDocumentPreviewPage extends StatefulWidget {
  const LaporanDocumentPreviewPage({
    super.key,
    required this.report,
    required this.judul,
    this.onExported,
  });

  final ComputedFinancialReport report;
  final String judul;
  final VoidCallback? onExported;

  @override
  State<LaporanDocumentPreviewPage> createState() =>
      _LaporanDocumentPreviewPageState();
}

class _LaporanDocumentPreviewPageState
    extends State<LaporanDocumentPreviewPage> {
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  Future<void> _exportPdf() async {
    if (_exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
      final bytes = await CelciousReportExport.buildTransactionReportPdf(
        widget.report,
        logoBytes: logoBytes,
      );
      await _saveExportFile(
        name: _safeFileName(widget.judul, widget.report.periodDateText),
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      widget.onExported?.call();
      _snack('Laporan PDF berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
      final bytes = CelciousReportExport.buildTransactionReportExcel(
        widget.report,
        logoBytes: logoBytes,
      );
      await _saveExportFile(
        name: _safeFileName(widget.judul, widget.report.periodDateText),
        bytes: bytes,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
      widget.onExported?.call();
      _snack('Laporan Excel (.xlsx) berhasil diunduh.');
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
        backgroundColor: error ? Colors.redAccent : _navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isPhone = screenW < 600;

    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 2,
        titleSpacing: 4,
        title: Text(
          widget.report.reportTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isPhone ? 13 : 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (isPhone) ...[
            IconButton(
              tooltip: 'Unduh PDF',
              onPressed: _exportingPdf ? null : _exportPdf,
              icon: _exportingPdf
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
              onPressed: _exportingExcel ? null : _exportExcel,
              icon: _exportingExcel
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
                onPressed: _exportingPdf ? null : _exportPdf,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _navy,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: _exportingPdf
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
                onPressed: _exportingExcel ? null : _exportExcel,
                style: FilledButton.styleFrom(
                  backgroundColor: _lightBlueBtn,
                  foregroundColor: _navy,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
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
                          color: _navy,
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
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final pad = isPhone ? 12.0 : 28.0;
          final availableW = (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

          return SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: Container(
                width: availableW,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFCCD9E6)),
                  boxShadow: _kCardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: availableW < 600
                    ? FittedBox(
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: 660,
                          child: _FinancialReportDocument(
                            report: widget.report,
                          ),
                        ),
                      )
                    : _FinancialReportDocument(report: widget.report),
              ),
            ),
          );
        },
      ),
    );
  }
}


// ============================================================
// KARTU PRATINJAU DOKUMEN LAPORAN KAS LACI (OWNER)
// ============================================================

class _CashDrawerDocumentCard extends StatefulWidget {
  const _CashDrawerDocumentCard({
    required this.report,
    required this.cardWidth,
    required this.onTap,
  });

  final CelciousCashDrawerReportData report;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  State<_CashDrawerDocumentCard> createState() =>
      _CashDrawerDocumentCardState();
}

class _CashDrawerDocumentCardState extends State<_CashDrawerDocumentCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        width: widget.cardWidth,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? _navy.withValues(alpha: 0.35)
                : const Color(0xFFD1DEE9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
              blurRadius: _hovered ? 18 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD9E2EC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IgnorePointer(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 660,
                            child: _CashDrawerReportDocument(
                              report: widget.report,
                              thumbnailPreview: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(15),
                    ),
                    border: Border(
                      top: BorderSide(color: Color(0xFFCDE0F0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A5B82),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.point_of_sale_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.report.reportTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Periode ${widget.report.periodDateText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.open_in_new_rounded,
                        color: _navy,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// KOMPONEN DOKUMEN LAPORAN KAS LACI PER SHIFT (BERLOGO)
// ============================================================

class _CashDrawerReportDocument extends StatelessWidget {
  const _CashDrawerReportDocument({
    required this.report,
    this.thumbnailPreview = false,
  });

  final CelciousCashDrawerReportData report;
  final bool thumbnailPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                      report.storeName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      report.address,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),

          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),

          Text(
            report.reportTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode ${report.periodDateText}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 14),

          // Modal Awal (sesuai format akuntansi kas laci)
          _cashSummaryBox(
            'Modal Awal',
            CelciousReportExport.formatRupiah(report.openingCash),
          ),

          const SizedBox(height: 14),

          // Tabel 7-kolom kronologis dengan running Saldo
          _CashDrawerAccountingTable(
            rows: thumbnailPreview
                ? report.allRows.take(6).toList()
                : report.allRows,
            totalPemasukan: report.totalPemasukan,
            totalPengeluaran: report.totalPengeluaran,
            saldoAkhir: report.saldoAkhir,
            placeholderRows: thumbnailPreview ? 5 : 6,
          ),

          const SizedBox(height: 14),

          // Ringkasan Rekonsiliasi: Uang Kas Di Laci & Selisih Kas
          _cashReconciliationBox(report),

          const SizedBox(height: 36),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mengetahui :',
                style: TextStyle(
                  color: _navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                report.locationDate,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 52),
          Row(
            children: [
              _signatureColumn('(${report.ownerName})', 'Owner'),
              _signatureColumn('(${report.kasirSiang})', 'Kasir Pagi'),
              _signatureColumn('(${report.kasirMalam})', 'Kasir Malam'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cashReconciliationBox(CelciousCashDrawerReportData report) {
    final selisih = report.selisihKas;
    final statusLabel = selisih == 0
        ? '(Balance / Tepat)'
        : selisih > 0
            ? '(Lebih)'
            : '(Kurang)';
    final selisihColor = selisih == 0
        ? const Color(0xFF007A51)
        : selisih > 0
            ? const Color(0xFF1A5B82)
            : const Color(0xFFC0392B);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _subtotalBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC5D7E8)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Uang Kas Di Laci',
                style: TextStyle(
                  color: _muted,
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                CelciousReportExport.formatRupiah(report.currentCash),
                style: const TextStyle(
                  color: _navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Selisih Kas',
                style: TextStyle(
                  color: _muted,
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${CelciousReportExport.formatRupiah(selisih)} $statusLabel',
                style: TextStyle(
                  color: selisihColor,
                  fontSize: 11.2,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cashSummaryBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _subtotalBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC5D7E8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: _navy,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _signatureColumn(String name, String role) {
    return Expanded(
      child: Column(
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            role,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CashDrawerAccountingTable extends StatelessWidget {
  const _CashDrawerAccountingTable({
    required this.rows,
    required this.totalPemasukan,
    required this.totalPengeluaran,
    required this.saldoAkhir,
    this.placeholderRows = 6,
  });

  final List<CelciousCashDrawerShiftRow> rows;
  final num totalPemasukan;
  final num totalPengeluaran;
  final num saldoAkhir;
  final int placeholderRows;

  @override
  Widget build(BuildContext context) {
    return Table(
      border: TableBorder.all(color: _tableBorder, width: 0.9),
      columnWidths: const {
        0: FixedColumnWidth(44),
        1: FixedColumnWidth(50),
        2: FlexColumnWidth(1.3),
        3: FlexColumnWidth(2.1),
        4: FlexColumnWidth(1.5),
        5: FlexColumnWidth(1.5),
        6: FlexColumnWidth(1.6),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(color: _navyBar),
          children: [
            for (final label in const [
              'No',
              'Waktu',
              'Nama Kasir',
              'Keterangan',
              'Pemasukan',
              'Pengeluaran',
              'Saldo',
            ])
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 8,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        if (rows.isEmpty)
          for (var i = 0; i < placeholderRows; i++)
            TableRow(
              children: [
                for (var c = 0; c < 7; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Text(
                      c >= 4 ? 'Rp.' : '',
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.2,
                      ),
                    ),
                  ),
              ],
            )
        else
          for (final item in rows)
            TableRow(
              children: [
                _cell('${item.no}', align: TextAlign.center),
                _cell(item.jam, align: TextAlign.center),
                _cell(item.namaKasir),
                _cell(item.keterangan),
                _cell(
                  item.pemasukan != null
                      ? CelciousReportExport.formatRupiah(item.pemasukan!)
                      : '-',
                  align: item.pemasukan != null
                      ? TextAlign.right
                      : TextAlign.center,
                  bold: item.pemasukan != null,
                  color: item.pemasukan != null
                      ? const Color(0xFF007A51)
                      : _muted,
                ),
                _cell(
                  item.pengeluaran != null
                      ? CelciousReportExport.formatRupiah(item.pengeluaran!)
                      : '-',
                  align: item.pengeluaran != null
                      ? TextAlign.right
                      : TextAlign.center,
                  bold: item.pengeluaran != null,
                  color: item.pengeluaran != null
                      ? const Color(0xFFC0392B)
                      : _muted,
                ),
                _cell(
                  CelciousReportExport.formatRupiah(item.saldo),
                  align: TextAlign.right,
                  bold: true,
                ),
              ],
            ),
        TableRow(
          decoration: const BoxDecoration(color: _subtotalBg),
          children: [
            _cell('Total', align: TextAlign.center, bold: true),
            const SizedBox.shrink(),
            const SizedBox.shrink(),
            const SizedBox.shrink(),
            _cell(
              CelciousReportExport.formatRupiah(totalPemasukan),
              align: TextAlign.right,
              bold: true,
              color: const Color(0xFF007A51),
            ),
            _cell(
              CelciousReportExport.formatRupiah(totalPengeluaran),
              align: TextAlign.right,
              bold: true,
              color: const Color(0xFFC0392B),
            ),
            _cell(
              CelciousReportExport.formatRupiah(saldoAkhir),
              align: TextAlign.right,
              bold: true,
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell(
    String text, {
    TextAlign align = TextAlign.left,
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          color: color ?? (bold ? _navy : const Color(0xFF1D3247)),
          fontSize: 10.0,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

// ============================================================
// HALAMAN PRATINJAU DOKUMEN LAPORAN KAS LACI (OWNER)
// ============================================================

class LaporanKasLaciPreviewPage extends StatefulWidget {
  const LaporanKasLaciPreviewPage({
    super.key,
    required this.report,
    required this.judul,
    this.onExported,
  });

  final CelciousCashDrawerReportData report;
  final String judul;
  final VoidCallback? onExported;

  @override
  State<LaporanKasLaciPreviewPage> createState() =>
      _LaporanKasLaciPreviewPageState();
}

class _LaporanKasLaciPreviewPageState extends State<LaporanKasLaciPreviewPage> {
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  Future<void> _exportPdf() async {
    if (_exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
      final bytes = await CelciousReportExport.buildCashDrawerReportPdf(
        widget.report,
        logoBytes: logoBytes,
      );
      await _saveExportFile(
        name: _safeFileName(widget.judul, widget.report.periodDateText),
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      widget.onExported?.call();
      _snack('Laporan Kas Laci PDF berhasil diunduh.');
    } catch (e) {
      _snack('Gagal mengunduh PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final logoBytes = await CelciousReportExport.loadBrandLogoBytes();
      final bytes = CelciousReportExport.buildCashDrawerReportExcel(
        widget.report,
        logoBytes: logoBytes,
      );
      await _saveExportFile(
        name: _safeFileName(widget.judul, widget.report.periodDateText),
        bytes: bytes,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
      widget.onExported?.call();
      _snack('Laporan Kas Laci Excel (.xlsx) berhasil diunduh.');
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
        backgroundColor: error ? Colors.redAccent : _navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isPhone = screenW < 600;

    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 2,
        titleSpacing: 4,
        title: Text(
          widget.report.reportTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isPhone ? 13 : 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (isPhone) ...[
            IconButton(
              tooltip: 'Unduh PDF',
              onPressed: _exportingPdf ? null : _exportPdf,
              icon: _exportingPdf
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
              onPressed: _exportingExcel ? null : _exportExcel,
              icon: _exportingExcel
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
                onPressed: _exportingPdf ? null : _exportPdf,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _navy,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: _exportingPdf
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
                onPressed: _exportingExcel ? null : _exportExcel,
                style: FilledButton.styleFrom(
                  backgroundColor: _lightBlueBtn,
                  foregroundColor: _navy,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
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
                          color: _navy,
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
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final pad = isPhone ? 12.0 : 28.0;
          final availableW = (constraints.maxWidth - pad * 2).clamp(260.0, 760.0);

          return SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: Container(
                width: availableW,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFCCD9E6)),
                  boxShadow: _kCardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: availableW < 600
                    ? FittedBox(
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: 660,
                          child: _CashDrawerReportDocument(
                            report: widget.report,
                          ),
                        ),
                      )
                    : _CashDrawerReportDocument(report: widget.report),
              ),
            ),
          );
        },
      ),
    );
  }
}


// ============================================================
// KARTU PRATINJAU DOKUMEN LAPORAN STOK & PRODUK (OWNER)
// ============================================================

class _StockReportDocumentCard extends StatefulWidget {
  const _StockReportDocumentCard({
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.cardWidth,
    required this.onTap,
  });

  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  State<_StockReportDocumentCard> createState() =>
      _StockReportDocumentCardState();
}

class _StockReportDocumentCardState extends State<_StockReportDocumentCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        width: widget.cardWidth,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? _navy.withValues(alpha: 0.35)
                : const Color(0xFFD1DEE9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
              blurRadius: _hovered ? 18 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD9E2EC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IgnorePointer(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 660,
                            child: _StockReportThumbnailDocument(
                              storeName: widget.storeName,
                              address: widget.address,
                              contactLine: widget.contactLine,
                              periodText: widget.periodText,
                              ownerName: widget.ownerName,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(15),
                    ),
                    border: Border(
                      top: BorderSide(color: Color(0xFFCDE0F0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E6B4E),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.inventory_2_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LAPORAN MANAJEMEN STOK',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            const Text(
                              'Persediaan, Kontrol Min & Waste',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _muted,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.open_in_new_rounded,
                        color: _navy,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StockReportThumbnailDocument extends StatelessWidget {
  const _StockReportThumbnailDocument({
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.periodText,
    required this.ownerName,
  });

  final String storeName;
  final String address;
  final String contactLine;
  final String periodText;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                        color: _navy,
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
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN MANAJEMEN STOK & KONTROL PERSEDIAAN',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode $periodText',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          _miniSection('1. Daftar Belanja Prioritas (Stok Minimum)', const [
            'No',
            'Nama Bahan',
            'Sisa Stok',
            'Saran Beli',
          ]),
          const SizedBox(height: 16),
          _miniSection('2. Pemakaian Bahan & Kontrol Overstock', const [
            'No',
            'Nama Bahan',
            'Pemakaian',
            'Status',
          ]),
          const SizedBox(height: 16),
          _miniSection('3. Rekap Persediaan & Waste', const [
            'No',
            'Bahan',
            'Stok / Min',
            'Nilai Aset',
          ]),
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Text(
                  '($ownerName)',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Owner',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniSection(String title, List<String> cols) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Table(
          border: TableBorder.all(color: _tableBorder, width: 0.9),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: _navyBar),
              children: [
                for (final c in cols)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 7,
                    ),
                    child: Text(
                      c,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            for (var i = 0; i < 3; i++)
              TableRow(
                children: [
                  for (var j = 0; j < cols.length; j++)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Text('', style: TextStyle(fontSize: 10)),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// KARTU DOKUMEN: LAPORAN PENJUALAN & ANALISIS PRODUK
// ============================================================

class _ProductReportDocumentCard extends StatefulWidget {
  const _ProductReportDocumentCard({
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.cardWidth,
    required this.onTap,
  });

  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  State<_ProductReportDocumentCard> createState() =>
      _ProductReportDocumentCardState();
}

class _ProductReportDocumentCardState
    extends State<_ProductReportDocumentCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        width: widget.cardWidth,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? _navy.withValues(alpha: 0.35)
                : const Color(0xFFD1DEE9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
              blurRadius: _hovered ? 18 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD9E2EC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IgnorePointer(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 660,
                            child: _ProductReportThumbnailDocument(
                              storeName: widget.storeName,
                              address: widget.address,
                              contactLine: widget.contactLine,
                              periodText: widget.periodText,
                              ownerName: widget.ownerName,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(15),
                    ),
                    border: Border(
                      top: BorderSide(color: Color(0xFFCDE0F0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF585CE5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.local_cafe_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LAPORAN PENJUALAN PRODUK',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            const Text(
                              'Best Seller, Slow Moving & Laba',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _muted,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.open_in_new_rounded,
                        color: _navy,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductReportThumbnailDocument extends StatelessWidget {
  const _ProductReportThumbnailDocument({
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.periodText,
    required this.ownerName,
  });

  final String storeName;
  final String address;
  final String contactLine;
  final String periodText;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                        color: _navy,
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
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN PENJUALAN & ANALISIS PRODUK CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode $periodText',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          _miniSection('1. Produk Paling Banyak Terjual (Best Seller)', const [
            'No',
            'Nama Produk',
            'Terjual',
            'Omzet',
            'Est. Laba',
          ]),
          const SizedBox(height: 18),
          _miniSection('2. Produk Kurang Laku (Slow Moving)', const [
            'No',
            'Nama Produk',
            'Kategori',
            'Terjual',
            'Status',
          ]),
          const SizedBox(height: 32),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Text(
                  '($ownerName)',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Owner',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniSection(String title, List<String> cols) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Table(
          border: TableBorder.all(color: _tableBorder, width: 0.9),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: _navyBar),
              children: [
                for (final c in cols)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 7,
                    ),
                    child: Text(
                      c,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            for (var i = 0; i < 4; i++)
              TableRow(
                children: [
                  for (var j = 0; j < cols.length; j++)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Text('', style: TextStyle(fontSize: 10)),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// RINGKASAN PERIODE AKTIF (JUMLAH TRANSAKSI & PENDAPATAN)
// ============================================================

class _PeriodSummaryStrip extends StatelessWidget {
  const _PeriodSummaryStrip({
    required this.periodeText,
    required this.totalTransaksi,
    required this.totalPendapatan,
    required this.totalTunai,
    required this.totalNonTunai,
    required this.totalPengeluaran,
  });

  final String periodeText;
  final int totalTransaksi;
  final num totalPendapatan;
  final num totalTunai;
  final num totalNonTunai;
  final num totalPengeluaran;

  @override
  Widget build(BuildContext context) {
    final bersih = totalPendapatan - totalPengeluaran;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _kSoftShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: _navy, size: 17),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Ringkasan Periode: $periodeText',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _pill(
                label: 'Total Transaksi',
                value: '$totalTransaksi Transaksi',
                color: _navy,
              ),
              _pill(
                label: 'Pendapatan (Omzet)',
                value: CelciousReportExport.formatRupiah(totalPendapatan),
                color: const Color(0xFF0B6285),
              ),
              _pill(
                label: 'Tunai / Non-Tunai',
                value:
                    '${CelciousReportExport.formatRupiah(totalTunai)} / ${CelciousReportExport.formatRupiah(totalNonTunai)}',
                color: _muted,
              ),
              _pill(
                label: 'Pendapatan Bersih',
                value: CelciousReportExport.formatRupiah(bersih),
                color: bersih >= 0
                    ? const Color(0xFF159B76)
                    : const Color(0xFFDC4C5B),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// KARTU DOKUMEN: GRAFIK & LAPORAN TAHUNAN + PENDAPATAN
// (DESAIN SERAGAM A4 DOKUMEN DENGAN KARTU LAPORAN LAINNYA)
// ============================================================

class _AnnualRevenueDocumentCard extends StatefulWidget {
  const _AnnualRevenueDocumentCard({
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.cardWidth,
    required this.onTap,
  });

  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  State<_AnnualRevenueDocumentCard> createState() =>
      _AnnualRevenueDocumentCardState();
}

class _AnnualRevenueDocumentCardState
    extends State<_AnnualRevenueDocumentCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        width: widget.cardWidth,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? _navy.withValues(alpha: 0.35)
                : const Color(0xFFD1DEE9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
              blurRadius: _hovered ? 18 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD9E2EC)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IgnorePointer(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 660,
                            child: _AnnualReportThumbnailDocument(
                              storeName: widget.storeName,
                              address: widget.address,
                              contactLine: widget.contactLine,
                              periodText: widget.periodText,
                              ownerName: widget.ownerName,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(15),
                    ),
                    border: Border(
                      top: BorderSide(color: Color(0xFFCDE0F0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B6285),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LAPORAN TAHUNAN TERPADU',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Semua Laporan Terpadu • ${widget.periodText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.open_in_new_rounded,
                        color: _navy,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnnualReportThumbnailDocument extends StatelessWidget {
  const _AnnualReportThumbnailDocument({
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.periodText,
    required this.ownerName,
  });

  final String storeName;
  final String address;
  final String contactLine;
  final String periodText;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                        color: _navy,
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
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),
          const Text(
            'LAPORAN TAHUNAN TERPADU CELCIOUS COFFEE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Rangkuman Transaksi, Kas, Produk & Stok ($periodText)',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF334B61),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '1. Grafik Pendapatan Bulanan (Januari - Desember)',
            style: TextStyle(
              color: _navy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 112,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border.all(color: _tableBorder, width: 0.9),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final h in const [
                  0.45, 0.62, 0.50, 0.78, 0.68, 0.85,
                  0.72, 0.90, 0.66, 0.80, 0.74, 0.95,
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: FractionallySizedBox(
                        heightFactor: h,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          decoration: BoxDecoration(
                            color: h > 0.8
                                ? const Color(0xFF159B76)
                                : _navy,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '2. Rekap Pendapatan & Pengeluaran Bulanan',
            style: TextStyle(
              color: _navy,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Table(
            border: TableBorder.all(color: _tableBorder, width: 0.9),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: _navyBar),
                children: [
                  for (final col in const [
                    'Bulan',
                    'Trx',
                    'Omzet',
                    'Pengeluaran',
                    'Bersih',
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 7,
                      ),
                      child: Text(
                        col,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              for (final b in const ['Januari', 'Februari', 'Maret', 'April'])
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      child: Text(
                        b,
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    for (var j = 0; j < 4; j++)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 7,
                        ),
                        child: Text('', style: TextStyle(fontSize: 10)),
                      ),
                  ],
                ),
              TableRow(
                decoration: const BoxDecoration(color: _subtotalBg),
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    child: Text(
                      'TOTAL TAHUN',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (var j = 0; j < 4; j++)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                      child: Text('', style: TextStyle(fontSize: 10)),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Text(
                  '($ownerName)',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Owner',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseReportDocumentCard extends StatelessWidget {
  const _ExpenseReportDocumentCard({
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.cardWidth,
    required this.onTap,
  });

  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _MiniA4ReportCard(
      cardWidth: cardWidth,
      badgeIcon: Icons.receipt_long_rounded,
      badgeColor: const Color(0xFFDC2626),
      footerTitle: 'LAPORAN PENGELUARAN',
      footerSubtitle: 'Kas Keluar & Belanja Stok',
      docTitle: 'LAPORAN PENGELUARAN CELCIOUS COFFEE',
      periodText: periodText,
      storeName: storeName,
      address: address,
      contactLine: contactLine,
      ownerName: ownerName,
      sections: const [
        (
          '1. Ringkasan Pengeluaran',
          ['Komponen', 'Jumlah', 'Nominal'],
        ),
        (
          '2. Pengeluaran Kas Laci (Operasional)',
          ['No', 'Waktu', 'Keterangan', 'Nominal'],
        ),
        (
          '3. Belanja / Restock Bahan Baku',
          ['No', 'Bahan Baku', 'Jumlah', 'Biaya'],
        ),
      ],
      onTap: onTap,
    );
  }
}

class _PaymentMethodReportDocumentCard extends StatelessWidget {
  const _PaymentMethodReportDocumentCard({
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.cardWidth,
    required this.onTap,
  });

  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final double cardWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _MiniA4ReportCard(
      cardWidth: cardWidth,
      badgeIcon: Icons.payments_rounded,
      badgeColor: const Color(0xFF0B6285),
      footerTitle: 'LAPORAN METODE BAYAR',
      footerSubtitle: 'Tunai, QRIS & Transfer',
      docTitle: 'LAPORAN METODE PEMBAYARAN CELCIOUS COFFEE',
      periodText: periodText,
      storeName: storeName,
      address: address,
      contactLine: contactLine,
      ownerName: ownerName,
      sections: const [
        (
          '1. Ringkasan Kanal Pembayaran',
          ['Kanal', 'Transaksi', 'Nominal'],
        ),
        (
          '2. Rincian Per Metode Pembayaran',
          ['No', 'Metode', 'Kategori', 'Nominal'],
        ),
      ],
      onTap: onTap,
    );
  }
}

class _MiniA4ReportCard extends StatefulWidget {
  const _MiniA4ReportCard({
    required this.cardWidth,
    required this.badgeIcon,
    required this.badgeColor,
    required this.footerTitle,
    required this.footerSubtitle,
    required this.docTitle,
    required this.periodText,
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.ownerName,
    required this.sections,
    required this.onTap,
  });

  final double cardWidth;
  final IconData badgeIcon;
  final Color badgeColor;
  final String footerTitle;
  final String footerSubtitle;
  final String docTitle;
  final String periodText;
  final String storeName;
  final String address;
  final String contactLine;
  final String ownerName;
  final List<(String, List<String>)> sections;
  final VoidCallback onTap;

  @override
  State<_MiniA4ReportCard> createState() => _MiniA4ReportCardState();
}

class _MiniA4ReportCardState extends State<_MiniA4ReportCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: widget.cardWidth,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered ? _navy : const Color(0xFFC8D7E5),
              width: _hovered ? 1.8 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: _navy.withValues(alpha: _hovered ? 0.22 : 0.12),
                blurRadius: _hovered ? 18 : 10,
                offset: Offset(0, _hovered ? 8 : 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: widget.onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                    child: AspectRatio(
                      aspectRatio: 0.72,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFD9E2EC)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: IgnorePointer(
                          child: FittedBox(
                            fit: BoxFit.fitWidth,
                            alignment: Alignment.topCenter,
                            clipBehavior: Clip.hardEdge,
                            child: SizedBox(
                              width: 660,
                              child: _MiniA4ThumbnailDocument(
                                storeName: widget.storeName,
                                address: widget.address,
                                contactLine: widget.contactLine,
                                docTitle: widget.docTitle,
                                periodText: widget.periodText,
                                ownerName: widget.ownerName,
                                sections: widget.sections,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAF3FB),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(15),
                      ),
                      border: Border(
                        top: BorderSide(color: Color(0xFFCDE0F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: widget.badgeColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            widget.badgeIcon,
                            color: Colors.white,
                            size: 13,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.footerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _navy,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                widget.footerSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 8.8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.open_in_new_rounded,
                          color: _navy,
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniA4ThumbnailDocument extends StatelessWidget {
  const _MiniA4ThumbnailDocument({
    required this.storeName,
    required this.address,
    required this.contactLine,
    required this.docTitle,
    required this.periodText,
    required this.ownerName,
    required this.sections,
  });

  final String storeName;
  final String address;
  final String contactLine;
  final String docTitle;
  final String periodText;
  final String ownerName;
  final List<(String, List<String>)> sections;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: _logoBlue,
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
                        color: _navy,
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
                        color: _muted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contactLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 74),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 2, color: _navy),
          const SizedBox(height: 14),
          Text(
            docTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periode $periodText',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          for (final (title, cols) in sections) ...[
            Text(
              title,
              style: const TextStyle(
                color: _navy,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Table(
              border: TableBorder.all(color: _tableBorder, width: 0.9),
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: _navyBar),
                  children: [
                    for (final c in cols)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 7,
                        ),
                        child: Text(
                          c,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                for (var i = 0; i < 3; i++)
                  TableRow(
                    children: [
                      for (var j = 0; j < cols.length; j++)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          child: Text('', style: TextStyle(fontSize: 10)),
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Text(
                  '($ownerName)',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Owner',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
