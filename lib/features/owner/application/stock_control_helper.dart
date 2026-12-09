import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Level kontrol stok berbasis batas minimum & batas maksimum (anti-menumpuk).
enum StockControlLevel {
  /// Stok <= 0 (habis total)
  habis,

  /// Stok > 0 dan <= stok_minimum (sudah masuk zona wajib restock)
  menipis,

  /// Stok > stok_minimum dan <= stok_minimum * 1.25 (peringatan dini sebelum habis)
  mendekatiMinimum,

  /// Stok berada di rentang aman (di atas peringatan dini s/d stok maksimum)
  aman,

  /// Stok > stok_maksimum (menumpuk / menahan modal kerja)
  berlebih,
}

/// Hasil evaluasi kontrol stok untuk satu bahan baku.
class StockControlEvaluation {
  const StockControlEvaluation({
    required this.idBahanBaku,
    required this.nama,
    required this.satuan,
    required this.stok,
    required this.stokMinimum,
    required this.stokMaksimum,
    required this.hargaBeli,
    required this.level,
    required this.perluRestock,
    required this.saranJumlahRestock,
    required this.modalTertanam,
    required this.modalBerlebih,
    required this.estimasiBiayaRestock,
    required this.alasanKontrol,
  });

  final int idBahanBaku;
  final String nama;
  final String satuan;
  final double stok;
  final double stokMinimum;
  final double stokMaksimum;
  final double hargaBeli;
  final StockControlLevel level;

  /// True jika stok sudah <= batas peringatan dini (stokMinimum * 1.25) atau habis.
  final bool perluRestock;

  /// Jumlah belanja yang disarankan agar stok kembali optimal tanpa menumpuk.
  final double saranJumlahRestock;

  /// Total modal yang tertanam pada stok bahan ini (stok * hargaBeli).
  final double modalTertanam;

  /// Modal yang tertahan karena kelebihan stok di atas stokMaksimum.
  final double modalBerlebih;

  /// Estimasi biaya belanja untuk saranJumlahRestock.
  final double estimasiBiayaRestock;

  /// Penjelasan singkat berbasis aturan kontrol stok (bukan restock berkala).
  final String alasanKontrol;

  bool get isUrgent =>
      level == StockControlLevel.habis || level == StockControlLevel.menipis;

  bool get isEarlyWarning => level == StockControlLevel.mendekatiMinimum;

  bool get isOverstock => level == StockControlLevel.berlebih;

  String get statusKey {
    switch (level) {
      case StockControlLevel.habis:
        return 'habis';
      case StockControlLevel.menipis:
        return 'menipis';
      case StockControlLevel.mendekatiMinimum:
        return 'mendekati_minimum';
      case StockControlLevel.aman:
        return 'aman';
      case StockControlLevel.berlebih:
        return 'berlebih';
    }
  }

  String get statusLabel {
    switch (level) {
      case StockControlLevel.habis:
        return 'Habis';
      case StockControlLevel.menipis:
        return 'Menipis';
      case StockControlLevel.mendekatiMinimum:
        return 'Hampir Minimum';
      case StockControlLevel.aman:
        return 'Aman';
      case StockControlLevel.berlebih:
        return 'Berlebih';
    }
  }
}

/// Hasil simulasi dampak penambahan stok (Restock) terhadap batas maksimum & modal.
class RestockImpact {
  const RestockImpact({
    required this.stokSetelah,
    required this.akanBerlebih,
    required this.masihAmanBelumPerluRestock,
    required this.kelebihanQty,
    required this.tambahanModal,
    required this.modalBerlebihSetelah,
    required this.pesanPeringatan,
  });

  final double stokSetelah;
  final bool akanBerlebih;
  final bool masihAmanBelumPerluRestock;
  final double kelebihanQty;
  final double tambahanModal;
  final double modalBerlebihSetelah;
  final String? pesanPeringatan;
}

/// Aturan bisnis kontrol stok berbasis stok minimum (Reorder Point)
/// dan batas stok maksimum (anti-menumpuk / anti-modal tertanam).
class StockControlHelper {
  StockControlHelper._();

  /// Rasio peringatan dini: notifikasi keluar ketika stok <= 125% dari stok_minimum,
  /// sehingga belanja dilakukan SEBELUM stok habis.
  static const double earlyWarningMultiplier = 1.25;

  /// Rasio default stok maksimum = 3x stok minimum jika belum diatur manual.
  static const double defaultMaxMultiplier = 3.0;

  static const String _maxStockPrefsKey = 'celcious_custom_max_stock_v1';
  static Map<int, double>? _customMaxCache;

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0.0;
  }

  static int _int(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  static String formatQty(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }

  /// Muat peta batas stok maksimum kustom per id_bahan_baku dari SharedPreferences.
  static Future<Map<int, double>> loadCustomMaxStocks() async {
    if (_customMaxCache != null) {
      return Map<int, double>.from(_customMaxCache!);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_maxStockPrefsKey);
      if (raw == null || raw.isEmpty) {
        _customMaxCache = {};
        return {};
      }
      final decoded = jsonDecode(raw);
      final map = <int, double>{};
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final id = int.tryParse(entry.key.toString());
          final val = _num(entry.value);
          if (id != null && val > 0) {
            map[id] = val;
          }
        }
      }
      _customMaxCache = map;
      return Map<int, double>.from(map);
    } catch (_) {
      _customMaxCache = {};
      return {};
    }
  }

  /// Simpan batas stok maksimum kustom untuk satu bahan baku.
  static Future<void> saveCustomMaxStock(int idBahanBaku, double? maxStock) async {
    final map = await loadCustomMaxStocks();
    if (maxStock == null || maxStock <= 0) {
      map.remove(idBahanBaku);
    } else {
      map[idBahanBaku] = maxStock;
    }
    _customMaxCache = map;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        map.map((k, v) => MapEntry(k.toString(), v)),
      );
      await prefs.setString(_maxStockPrefsKey, encoded);
    } catch (_) {}
  }

  /// Hitung batas stok maksimum efektif (dari backend jika ada, lalu kustom lokal, lalu default 3x minimum).
  static double resolveMaxStock(
    Map<String, dynamic> row, {
    Map<int, double>? customMaxMap,
  }) {
    final backendMax = _num(row['stok_maksimum'] ?? row['stok_max']);
    if (backendMax > 0) return backendMax;

    final id = _int(row['id_bahan_baku'] ?? row['id']);
    final custom = customMaxMap?[id] ?? _customMaxCache?[id];
    if (custom != null && custom > 0) return custom;

    final minStok = _num(row['stok_minimum']);
    if (minStok > 0) return minStok * defaultMaxMultiplier;
    return 0;
  }

  /// Evaluasi status kontrol stok untuk satu baris bahan baku.
  static StockControlEvaluation evaluate(
    Map<String, dynamic> row, {
    Map<int, double>? customMaxMap,
  }) {
    final id = _int(row['id_bahan_baku'] ?? row['id']);
    final nama = (row['nama_bahan_baku'] ?? row['nama'] ?? 'Bahan Baku')
        .toString()
        .trim();
    final satuan = (row['satuan'] ?? '').toString().trim();
    final stok = _num(row['stok']);
    final minStok = _num(row['stok_minimum']);
    final hargaBeli = _num(row['harga_beli']);
    final maxStok = resolveMaxStock(row, customMaxMap: customMaxMap);
    final earlyThreshold = minStok > 0 ? minStok * earlyWarningMultiplier : 0.0;

    final StockControlLevel level;
    if (stok <= 0) {
      level = StockControlLevel.habis;
    } else if (minStok > 0 && stok <= minStok) {
      level = StockControlLevel.menipis;
    } else if (minStok > 0 && stok <= earlyThreshold) {
      level = StockControlLevel.mendekatiMinimum;
    } else if (maxStok > 0 && stok > maxStok) {
      level = StockControlLevel.berlebih;
    } else {
      level = StockControlLevel.aman;
    }

    final perluRestock =
        level == StockControlLevel.habis ||
        level == StockControlLevel.menipis ||
        level == StockControlLevel.mendekatiMinimum;

    double saranRestock = 0;
    if (perluRestock) {
      if (maxStok > stok) {
        saranRestock = (maxStok - stok).ceilToDouble();
      } else if (minStok > 0) {
        saranRestock = ((minStok * 2) - stok).clamp(1, double.infinity).ceilToDouble();
      } else {
        saranRestock = 10;
      }
    }

    final modalTertanam = (stok > 0 ? stok : 0) * hargaBeli;
    final kelebihanQty = (maxStok > 0 && stok > maxStok) ? (stok - maxStok) : 0.0;
    final modalBerlebih = kelebihanQty * hargaBeli;
    final estimasiBiayaRestock = saranRestock * hargaBeli;

    final String alasan;
    switch (level) {
      case StockControlLevel.habis:
        alasan =
            'Stok habis (0 $satuan). Segera restock ${formatQty(saranRestock)} $satuan agar operasional kasir tidak terhenti.';
        break;
      case StockControlLevel.menipis:
        alasan =
            'Stok ${formatQty(stok)} $satuan telah menyentuh batas minimum (${formatQty(minStok)} $satuan). Disarankan restock ${formatQty(saranRestock)} $satuan sekarang.';
        break;
      case StockControlLevel.mendekatiMinimum:
        alasan =
            'Peringatan dini: sisa ${formatQty(stok)} $satuan mendekati batas minimum (${formatQty(minStok)} $satuan). Siapkan pembelian ${formatQty(saranRestock)} $satuan sebelum habis.';
        break;
      case StockControlLevel.berlebih:
        alasan =
            'Stok menumpuk (${formatQty(stok)} > maks ${formatQty(maxStok)} $satuan). Tunda pengadaan agar modal tidak tertanam.';
        break;
      case StockControlLevel.aman:
        alasan = minStok <= 0
            ? 'Atur batas stok minimum agar notifikasi dini & kontrol pengadaan aktif.'
            : 'Stok masih aman di atas minimum. Tidak perlu restock berkala agar stok tidak menumpuk.';
        break;
    }

    return StockControlEvaluation(
      idBahanBaku: id,
      nama: nama,
      satuan: satuan,
      stok: stok,
      stokMinimum: minStok,
      stokMaksimum: maxStok,
      hargaBeli: hargaBeli,
      level: level,
      perluRestock: perluRestock,
      saranJumlahRestock: saranRestock,
      modalTertanam: modalTertanam,
      modalBerlebih: modalBerlebih,
      estimasiBiayaRestock: estimasiBiayaRestock,
      alasanKontrol: alasan,
    );
  }

  /// Simulasi dampak restock sebelum disimpan (mencegah overstock / belanja tidak perlu).
  static RestockImpact evaluateRestockInput({
    required StockControlEvaluation eval,
    required double jumlahMasuk,
    double? hargaBeliSatuan,
  }) {
    final harga = hargaBeliSatuan ?? eval.hargaBeli;
    final stokSetelah = eval.stok + jumlahMasuk;
    final akanBerlebih = eval.stokMaksimum > 0 && stokSetelah > eval.stokMaksimum;
    final kelebihanQty = akanBerlebih ? (stokSetelah - eval.stokMaksimum) : 0.0;
    final masihAman = !eval.perluRestock;
    final tambahanModal = jumlahMasuk * harga;
    final modalBerlebihSetelah = kelebihanQty * harga;

    String? pesan;
    if (akanBerlebih && masihAman) {
      pesan =
          'Stok saat ini masih aman (${formatQty(eval.stok)} ${eval.satuan}) dan penambahan ini akan melebihi batas maksimum (${formatQty(eval.stokMaksimum)} ${eval.satuan}). Restock seharusnya menunggu stok mendekati minimum agar modal tidak tertanam.';
    } else if (akanBerlebih) {
      pesan =
          'Jumlah masuk melebihi batas maksimum (${formatQty(eval.stokMaksimum)} ${eval.satuan}) sebesar ${formatQty(kelebihanQty)} ${eval.satuan}. Disarankan beli ${formatQty(eval.saranJumlahRestock)} ${eval.satuan} saja agar stok tidak menumpuk.';
    } else if (masihAman && eval.stokMinimum > 0) {
      pesan =
          'Stok masih di atas batas minimum (${formatQty(eval.stokMinimum)} ${eval.satuan}). Pertimbangkan menunda belanja hingga stok menipis agar perputaran modal tetap sehat.';
    }

    return RestockImpact(
      stokSetelah: stokSetelah,
      akanBerlebih: akanBerlebih,
      masihAmanBelumPerluRestock: masihAman,
      kelebihanQty: kelebihanQty,
      tambahanModal: tambahanModal,
      modalBerlebihSetelah: modalBerlebihSetelah,
      pesanPeringatan: pesan,
    );
  }

  /// Hitung estimasi berapa porsi maksimal suatu menu bisa dibuat berdasarkan stok bahan resep saat ini.
  /// Mengembalikan null jika resep kosong.
  static RecipePortionEstimate? estimateRecipePortions({
    required List<Map<String, dynamic>> resepItems,
    required Map<int, Map<String, dynamic>> bahanById,
  }) {
    if (resepItems.isEmpty) return null;
    int? minPortions;
    String? limitingBahan;
    bool hasMenipisOrHabis = false;

    for (final item in resepItems) {
      final idBahan = _int(item['id_bahan_baku']);
      final takaran = _num(item['jumlah']);
      if (takaran <= 0) continue;

      final bahan = bahanById[idBahan];
      final stok = bahan != null
          ? _num(bahan['stok'])
          : _num(item['stok_tersedia'] ?? item['stok']);
      final nama = (bahan?['nama_bahan_baku'] ??
              item['nama_bahan_baku'] ??
              'Bahan #$idBahan')
          .toString();
      final minStok = bahan != null ? _num(bahan['stok_minimum']) : 0.0;

      if (stok <= 0 || (minStok > 0 && stok <= minStok * earlyWarningMultiplier)) {
        hasMenipisOrHabis = true;
      }

      final porsi = stok <= 0 ? 0 : (stok / takaran).floor();
      if (minPortions == null || porsi < minPortions) {
        minPortions = porsi;
        limitingBahan = nama;
      }
    }

    if (minPortions == null) return null;
    return RecipePortionEstimate(
      maxPortions: minPortions,
      limitingIngredient: limitingBahan ?? '-',
      hasLowStockIngredient: hasMenipisOrHabis,
    );
  }
}

class RecipePortionEstimate {
  const RecipePortionEstimate({
    required this.maxPortions,
    required this.limitingIngredient,
    required this.hasLowStockIngredient,
  });

  final int maxPortions;
  final String limitingIngredient;
  final bool hasLowStockIngredient;
}
