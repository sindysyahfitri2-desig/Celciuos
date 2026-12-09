import 'package:flutter_test/flutter_test.dart';
import 'package:kasir_celcious_coffe/features/owner/application/kt_model.dart';
import 'package:kasir_celcious_coffe/features/owner/application/stock_control_helper.dart';
import 'package:kasir_celcious_coffe/features/reports/application/annual_revenue_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/celcious_report_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_metode_bayar_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_pengeluaran_export.dart';
import 'package:kasir_celcious_coffe/features/reports/application/laporan_produk_export.dart';

void main() {
  group('StockControlHelper (Kontrol Stok Berbasis Minimum & Anti-Menumpuk)', () {
    test('memunculkan peringatan dini (mendekatiMinimum) sebelum stok habis', () {
      final eval = StockControlHelper.evaluate({
        'id_bahan_baku': 1,
        'nama_bahan_baku': 'Susu Full Cream',
        'satuan': 'ml',
        'stok': 1200, // 120% dari minimum 1000 -> sudah masuk zona peringatan dini (<= 125%)
        'stok_minimum': 1000,
        'harga_beli': 20,
      });

      expect(eval.level, StockControlLevel.mendekatiMinimum);
      expect(eval.perluRestock, isTrue);
      expect(eval.stokMaksimum, 3000);
      expect(eval.saranJumlahRestock, 1800);
    });

    test('menandai stok menipis dan habis dengan saran restock optimal', () {
      final menipis = StockControlHelper.evaluate({
        'id_bahan_baku': 2,
        'nama_bahan_baku': 'Biji Kopi Arabika',
        'satuan': 'gram',
        'stok': 500,
        'stok_minimum': 500,
        'harga_beli': 300,
      });
      expect(menipis.level, StockControlLevel.menipis);
      expect(menipis.isUrgent, isTrue);
      expect(menipis.saranJumlahRestock, 1000); // max 1500 - 500

      final habis = StockControlHelper.evaluate({
        'id_bahan_baku': 3,
        'nama_bahan_baku': 'Sirup Vanilla',
        'satuan': 'ml',
        'stok': 0,
        'stok_minimum': 200,
        'harga_beli': 150,
      });
      expect(habis.level, StockControlLevel.habis);
      expect(habis.isUrgent, isTrue);
      expect(habis.saranJumlahRestock, 600);
    });

    test('mendeteksi stok berlebih (overstock) & menghitung modal tertanam berlebih', () {
      final over = StockControlHelper.evaluate({
        'id_bahan_baku': 4,
        'nama_bahan_baku': 'Gula Aren',
        'satuan': 'gram',
        'stok': 4000, // batas maks default 3 * 1000 = 3000 -> lebih 1000g
        'stok_minimum': 1000,
        'harga_beli': 50,
      });

      expect(over.level, StockControlLevel.berlebih);
      expect(over.isOverstock, isTrue);
      expect(over.perluRestock, isFalse);
      expect(over.modalTertanam, 200000);
      expect(over.modalBerlebih, 50000);
    });

    test('memberikan peringatan jika restock dilakukan saat stok masih aman / menyebabkan overstock', () {
      final aman = StockControlHelper.evaluate({
        'id_bahan_baku': 5,
        'nama_bahan_baku': 'Bubuk Matcha',
        'satuan': 'gram',
        'stok': 2000,
        'stok_minimum': 1000,
        'harga_beli': 100,
      });

      final impact = StockControlHelper.evaluateRestockInput(
        eval: aman,
        jumlahMasuk: 1500, // jadi 3500 > maks 3000
      );

      expect(impact.masihAmanBelumPerluRestock, isTrue);
      expect(impact.akanBerlebih, isTrue);
      expect(impact.kelebihanQty, 500);
      expect(impact.pesanPeringatan, isNotNull);
    });

    test('menghitung estimasi porsi resep berdasarkan stok bahan baku saat ini', () {
      final est = StockControlHelper.estimateRecipePortions(
        resepItems: [
          {'id_bahan_baku': 1, 'jumlah': 150}, // Susu 150ml -> 1500/150 = 10 porsi
          {'id_bahan_baku': 2, 'jumlah': 18}, // Kopi 18g -> 90/18 = 5 porsi (pembatas)
        ],
        bahanById: {
          1: {'nama_bahan_baku': 'Susu', 'stok': 1500, 'stok_minimum': 500},
          2: {'nama_bahan_baku': 'Kopi', 'stok': 90, 'stok_minimum': 100},
        },
      );

      expect(est, isNotNull);
      expect(est!.maxPortions, 5);
      expect(est.limitingIngredient, 'Kopi');
      expect(est.hasLowStockIngredient, isTrue);
    });
  });

  group('Total Transaksi Keseluruhan (Laporan & RekapShift)', () {
    test('CelciousTransactionReportData menghitung total transaksi & total item lintas shift', () {
      const report = CelciousTransactionReportData(
        storeName: 'Celcious Coffee',
        address: 'Jl. Contoh',
        contactLine: '0812',
        reportTitle: 'LAPORAN TRANSAKSI',
        periodDateText: '9 Desember 2026',
        siangRows: [
          CelciousShiftTransactionRow(
            no: 1,
            jam: '12:00',
            idPemesanan: 'TRX-1',
            namaKasir: 'Budi',
            pesanan: 'Latte (2)',
            jumlahPemesanan: 2,
            metodePembayaran: 'Cash',
            totalHarga: 50000,
          ),
        ],
        malamRows: [
          CelciousShiftTransactionRow(
            no: 1,
            jam: '19:00',
            idPemesanan: 'TRX-2',
            namaKasir: 'Siti',
            pesanan: 'Americano (3)',
            jumlahPemesanan: 3,
            metodePembayaran: 'QRIS',
            totalHarga: 60000,
          ),
          CelciousShiftTransactionRow(
            no: 2,
            jam: '20:30',
            idPemesanan: 'TRX-3',
            namaKasir: 'Siti',
            pesanan: 'Matcha',
            jumlahPemesanan: 1,
            metodePembayaran: 'Cash',
            totalHarga: 25000,
          ),
        ],
        totalSiang: 50000,
        totalMalam: 85000,
        kasirSiang: 'Budi',
        kasirMalam: 'Siti',
        ownerName: 'Daniel',
        locationDate: '9 Desember 2026',
      );

      expect(report.totalTransaksi, 3);
      expect(report.totalItemSiang, 2);
      expect(report.totalItemMalam, 4);
      expect(report.totalItemKeseluruhan, 6);
      expect(report.grandTotal, 135000);
    });

    test('RekapShift menghitung totalTransaksi gabungan Tunai + QRIS', () {
      final rekap = RekapShift(
        tanggal: DateTime(2026, 12, 9),
        namaShift: 'Shift Pagi',
        rentangJam: '11:00 - 17:00',
        namaKasir: 'Budi',
        statusShift: 'Aktif',
        modalAwal: 500000,
        serahTerima: 'Owner',
        penjualanTunai: 200000,
        jumlahTransaksiTunai: 8,
        penjualanQr: 350000,
        jumlahTransaksiQr: 12,
        transaksi: const [],
      );

      expect(rekap.totalTransaksi, 20);
      expect(rekap.totalPenjualan, 550000);
    });
  });

  group('AnnualRevenueExport (Ekspor PDF & Excel Laporan Tahunan)', () {
    final sampleYear = AnnualRevenueSnapshot(
      year: 2026,
      months: [
        for (var m = 1; m <= 12; m++)
          MonthlyRevenueSummary(
            month: m,
            transactionCount: m * 10,
            revenue: m * 500000.0,
            cashRevenue: m * 300000.0,
            nonCashRevenue: m * 200000.0,
            expense: m * 75000.0,
            tax: m * 25000.0,
          ),
      ],
      kasModalAwal: 2000000,
      kasPemasukanLain: 500000,
      kasKeluarRows: const [
        {'keterangan': 'Operasional Laci', 'nominal': 5850000},
      ],
      restockExpenseRows: const [
        {'nama_bahan_baku': 'Susu UHT', 'jumlah': 10000, 'satuan': 'ml', 'total_harga': 8500000},
      ],
      paymentMethods: const [
        PaymentMethodSummaryRow(metode: 'Cash', isCash: true, transactionCount: 468, totalNominal: 23400000),
        PaymentMethodSummaryRow(metode: 'QRIS', isCash: false, transactionCount: 312, totalNominal: 15600000),
      ],
      totalPorsiProduk: 780,
      totalOmzetProduk: 39000000,
      totalHppProduk: 15000000,
      topProducts: const [
        {
          'nama_produk': '2 Shot Espreso',
          'kategori': 'Americano',
          'total_terjual': 120,
          'total_omzet': 1800000,
          'estimasi_hpp': 720000,
          'estimasi_laba': 1080000,
        },
      ],
      totalNilaiPersediaan: 6688165,
      totalBiayaRestock: 8500000,
      totalKerugianWaste: 120000,
      totalBahanAktif: 46,
      totalBahanPerluRestock: 2,
      totalBahanOverstock: 4,
      modalTertahanOverstock: 450000,
    );

    test('menghitung agregasi tahunan lintas modul dengan akurat', () {
      expect(sampleYear.totalTransactions, 780);
      expect(sampleYear.totalRevenue, 39000000);
      expect(sampleYear.totalExpense, 5850000);
      expect(sampleYear.totalNetIncome, 33150000);
      expect(sampleYear.totalLabaProduk, 24000000);
      expect(sampleYear.kasSaldoBersih, 20050000);
      expect(sampleYear.totalPengeluaranRestock, 8500000);
      expect(sampleYear.totalPengeluaranGabungan, 14350000);
      expect(sampleYear.paymentMethods.length, 2);
    });

    test('buildPdfBytes menghasilkan file PDF tahunan yang valid', () async {
      final bytes = await AnnualRevenueExport.buildPdfBytes(
        sampleYear,
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('buildExcelBytes menghasilkan file XLSX tahunan yang valid', () {
      final bytes = AnnualRevenueExport.buildExcelBytes(
        sampleYear,
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(2)), 'PK');
    });
  });

  group('LaporanProdukExport (Laporan Produk Terpisah dari Stok)', () {
    final sampleLaporan = <String, dynamic>{
      'ringkasan': {'total_item_terjual': 15},
      'produk_terlaris': [
        {
          'nama_produk': '2 Shot Espreso',
          'kategori': 'Americano',
          'total_terjual': 10,
          'total_omzet': 150000,
          'estimasi_hpp': 60000,
          'estimasi_laba': 90000,
        },
        {
          'nama_produk': 'Aren Latte',
          'kategori': 'Latte',
          'total_terjual': 5,
          'total_omzet': 110000,
          'estimasi_hpp': 45000,
          'estimasi_laba': 65000,
        },
      ],
      'produk_kurang_laku': [
        {
          'nama_produk': 'Blue Motions',
          'kategori': 'Refresh',
          'total_terjual': 0,
          'total_omzet': 0,
          'estimasi_hpp': 0,
          'estimasi_laba': 0,
        },
      ],
    };

    test('buildPdfBytes menghasilkan PDF Laporan Penjualan Produk yang valid', () async {
      final bytes = await LaporanProdukExport.buildPdfBytes(
        laporan: sampleLaporan,
        labelPeriode: 'Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('buildExcelBytes menghasilkan XLSX Laporan Penjualan Produk yang valid', () {
      final bytes = LaporanProdukExport.buildExcelBytes(
        laporan: sampleLaporan,
        labelPeriode: 'Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(2)), 'PK');
    });
  });

  group('LaporanPengeluaranExport (Kas Keluar + Belanja Stok)', () {
    final kasKeluar = <Map<String, dynamic>>[
      {
        'waktu': '2026-12-09T09:15:00Z',
        'nama_kasir': 'Marisya',
        'keterangan': 'Beli Es Batu & Galon Tambahan',
        'nominal': 45000,
      },
    ];
    final restockRows = <Map<String, dynamic>>[
      {
        'created_at': '2026-12-09T08:00:00Z',
        'nama_bahan_baku': 'Susu Full Cream',
        'satuan': 'ml',
        'jumlah': 6000,
        'supplier': 'PT Dairy Nusantara',
        'total_harga': 120000,
      },
    ];

    test('buildPdfBytes menghasilkan PDF Laporan Pengeluaran yang valid', () async {
      final bytes = await LaporanPengeluaranExport.buildPdfBytes(
        kasKeluarRows: kasKeluar,
        restockRows: restockRows,
        labelPeriode: '9 Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('buildExcelBytes menghasilkan XLSX Laporan Pengeluaran yang valid', () {
      final bytes = LaporanPengeluaranExport.buildExcelBytes(
        kasKeluarRows: kasKeluar,
        restockRows: restockRows,
        labelPeriode: '9 Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(2)), 'PK');
    });
  });

  group('LaporanMetodeBayarExport (Tunai, QRIS, Transfer)', () {
    test('aggregateFromLaporanData mengagregasi dari rincian_metode dan fallback transaksi', () {
      final fromRingkasan = LaporanMetodeBayarExport.aggregateFromLaporanData({
        'ringkasan': {
          'rincian_metode': [
            {'nama_metode': 'QRIS', 'total_transaksi': 12, 'total_nominal': 360000},
            {'nama_metode': 'Cash', 'total_transaksi': 8, 'total_nominal': 200000},
          ],
        },
      });
      expect(fromRingkasan.length, 2);
      expect(fromRingkasan.first.metode, 'QRIS');
      expect(fromRingkasan.first.isCash, isFalse);
      expect(fromRingkasan.last.metode, 'Cash');
      expect(fromRingkasan.last.isCash, isTrue);

      final fromTrx = LaporanMetodeBayarExport.aggregateFromLaporanData({
        'transaksi': [
          {
            'status_bayar': 'lunas',
            'total': 50000,
            'metode_pembayaran': {'nama_metode': 'Transfer BCA'},
          },
          {
            'status_bayar': 'lunas',
            'total': 25000,
            'metode_pembayaran': {'nama_metode': 'Cash'},
          },
          {
            'status_bayar': 'batal',
            'total': 99000,
            'metode_pembayaran': {'nama_metode': 'Cash'},
          },
        ],
      });
      expect(fromTrx.length, 2);
      expect(fromTrx.first.metode, 'Transfer BCA');
      expect(fromTrx.first.totalNominal, 50000);
      expect(fromTrx.last.totalNominal, 25000);
    });

    test('buildPdfBytes & buildExcelBytes menghasilkan file Laporan Metode Bayar yang valid', () async {
      const methods = [
        PaymentMethodSummaryRow(
          metode: 'QRIS',
          isCash: false,
          transactionCount: 12,
          totalNominal: 360000,
        ),
        PaymentMethodSummaryRow(
          metode: 'Cash',
          isCash: true,
          transactionCount: 8,
          totalNominal: 200000,
        ),
      ];
      final pdfBytes = await LaporanMetodeBayarExport.buildPdfBytes(
        methods: methods,
        labelPeriode: '9 Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(pdfBytes.length, greaterThan(1000));
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      final xlsxBytes = LaporanMetodeBayarExport.buildExcelBytes(
        methods: methods,
        labelPeriode: '9 Desember 2026',
        ownerNameOverride: 'Agung Prasetyo',
        printedAt: DateTime(2026, 12, 9),
      );
      expect(xlsxBytes.length, greaterThan(1000));
      expect(String.fromCharCodes(xlsxBytes.take(2)), 'PK');
    });
  });
}
