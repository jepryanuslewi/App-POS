import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class OrderPdfRowData {
  const OrderPdfRowData({
    required this.invoice,
    required this.waktu,
    required this.kasir,
    required this.tipePesanan,
    required this.metodePembayaran,
    required this.totalHarga,
  });

  final String invoice;
  final String waktu;
  final String kasir;
  final String tipePesanan;
  final String metodePembayaran;
  final int totalHarga;
}

class OrdersPdfExporter {
  const OrdersPdfExporter._();

  static Future<void> exportFilteredOrders({
    required List<OrderPdfRowData> rows,
    required int totalOmzet,
    required String filterLabel,
    required String searchQuery,
    required String generatedAtLabel,
    required String filePrefix,
    required String Function(int amount) formatRupiah,
  }) async {
    final bytes = await _buildPdfBytes(
      rows: rows,
      totalOmzet: totalOmzet,
      filterLabel: filterLabel,
      searchQuery: searchQuery,
      generatedAtLabel: generatedAtLabel,
      formatRupiah: formatRupiah,
    );

    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'riwayat_order_${filePrefix}_$stamp.pdf',
    );
  }

  static Future<Uint8List> _buildPdfBytes({
    required List<OrderPdfRowData> rows,
    required int totalOmzet,
    required String filterLabel,
    required String searchQuery,
    required String generatedAtLabel,
    required String Function(int amount) formatRupiah,
  }) async {
    final doc = pw.Document();
    final searchNote = searchQuery.trim().isEmpty ? '-' : searchQuery.trim();

    final tableRows = List<List<String>>.generate(rows.length, (index) {
      final row = rows[index];
      return [
        '${index + 1}',
        row.invoice,
        row.waktu,
        row.kasir,
        row.tipePesanan.isNotEmpty ? row.tipePesanan : '-',
        row.metodePembayaran.toUpperCase(),
        formatRupiah(row.totalHarga),
      ];
    });

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Geprek Brother',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#E84A1B'),
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Laporan Riwayat Order',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Filter: $filterLabel',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Pencarian: $searchNote',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text(
                    'Dicetak: $generatedAtLabel',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FAF7F5'),
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Transaksi: ${rows.length} order',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Total Pendapatan: ${formatRupiah(totalOmzet)}',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#E84A1B'),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          if (rows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 24),
              child: pw.Center(
                child: pw.Text(
                  'Tidak ada transaksi pada filter yang dipilih.',
                  style: const pw.TextStyle(color: PdfColors.grey600),
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'No',
                'Invoice',
                'Waktu',
                'Kasir',
                'Tipe',
                'Metode',
                'Total',
              ],
              data: tableRows,
              headerStyle: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F3D4C'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 6,
              ),
              rowDecoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.6),
                ),
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(28),
                1: const pw.FlexColumnWidth(1.6),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.1),
                4: const pw.FlexColumnWidth(1.0),
                5: const pw.FlexColumnWidth(0.9),
                6: const pw.FlexColumnWidth(1.2),
              },
              cellAlignments: {
                0: pw.Alignment.center,
                6: pw.Alignment.centerRight,
              },
            ),
        ],
      ),
    );

    return doc.save();
  }
}