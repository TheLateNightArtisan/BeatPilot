import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class RegisterProductCol {
  final String id;
  final String name;
  final String label;
  final String unit;
  final int packSize;
  final int sortOrder;

  const RegisterProductCol({
    required this.id,
    required this.name,
    required this.label,
    required this.unit,
    required this.packSize,
    required this.sortOrder,
  });
}

class RegisterQtyPair {
  final int main;
  final int loose;

  const RegisterQtyPair({this.main = 0, this.loose = 0});

  bool get isZero => main == 0 && loose == 0;

  RegisterQtyPair normalized(int packSize) {
    int m = main;
    int l = loose;
    if (packSize > 1 && l >= packSize) {
      m += l ~/ packSize;
      l = l % packSize;
    }
    return RegisterQtyPair(main: m, loose: l);
  }

  String format({bool showZero = false}) {
    if (main == 0 && loose == 0) return showZero ? '0' : '';
    if (main > 0 && loose > 0) return '$main.$loose';
    if (main > 0) return '$main';
    return '0.$loose';
  }
}

class RegisterDaySection {
  final String date;
  final List<Map<String, dynamic>> rows;
  final double totalAmount;
  final Map<String, RegisterQtyPair> totals;

  const RegisterDaySection({
    required this.date,
    required this.rows,
    required this.totalAmount,
    required this.totals,
  });
}

class BookingRegisterExportService {
  static String formatInrPlain(double val) {
    if (val == val.roundToDouble()) {
      return NumberFormat('#,##0', 'en_IN').format(val.round());
    }
    return NumberFormat('#,##0.00', 'en_IN').format(val);
  }

  /// Build offline A4 Landscape PDF or Excel (.xlsx) bytes from cached products + executive local bookings.
  static Future<Uint8List> buildOfflineRegister({
    required String format,
    required String period,
    required String fromDate,
    required String toDate,
    required String tenantName,
    required String executiveName,
    required String beatLabel,
    String? beatId,
    required List<Map<String, dynamic>> products,
    required List<Map<String, dynamic>> bookings,
    bool includeZeroItems = true,
    String pageMode = 'auto_pack',
  }) async {
    final sortedCatalog = List<Map<String, dynamic>>.from(products)
      ..sort((a, b) {
        final s1 = (a['sort_order'] as num?)?.toInt() ?? 0;
        final s2 = (b['sort_order'] as num?)?.toInt() ?? 0;
        if (s1 != s2) return s1.compareTo(s2);
        return (a['name']?.toString() ?? '').compareTo(b['name']?.toString() ?? '');
      });

    final Map<String, RegisterProductCol> colsById = {};
    for (final p in sortedCatalog) {
      final id = p['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final name = p['name']?.toString() ?? 'Item';
      final shortName = p['short_name']?.toString().trim();
      colsById[id] = RegisterProductCol(
        id: id,
        name: name,
        label: (shortName != null && shortName.isNotEmpty) ? shortName : name,
        unit: p['unit']?.toString() ?? 'Bag',
        packSize: ((p['pack_size'] as num?)?.toInt() ?? 1).clamp(1, 999999),
        sortOrder: (p['sort_order'] as num?)?.toInt() ?? 0,
      );
    }

    // Filter active bookings within date range and optional beat
    final filtered = bookings.where((b) {
      final status = (b['status']?.toString() ?? '').toLowerCase();
      if (status == 'cancelled' || status == 'quarantined') return false;
      final dRaw = (b['booking_date']?.toString() ?? '');
      final dateStr = dRaw.length >= 10 ? dRaw.substring(0, 10) : dRaw;
      if (dateStr.compareTo(fromDate) < 0 || dateStr.compareTo(toDate) > 0) {
        return false;
      }
      if (beatId != null && beatId.isNotEmpty) {
        final bBeatId = b['beat_id']?.toString() ?? '';
        final bBeatName = b['beat_name']?.toString() ?? '';
        if (bBeatId.isNotEmpty && bBeatId != beatId) return false;
        if (bBeatId.isEmpty && bBeatName != beatLabel) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final dA = a['booking_date']?.toString() ?? '';
        final dB = b['booking_date']?.toString() ?? '';
        if (dA != dB) return dA.compareTo(dB);
        return (a['created_at']?.toString() ?? '').compareTo(b['created_at']?.toString() ?? '');
      });

    bool hasAnyArea = false;
    final Map<String, List<Map<String, dynamic>>> groupedByDay = {};
    final Map<String, ({int main, int loose})> grandRaw = {};
    double grandAmount = 0.0;

    for (final b in filtered) {
      final dRaw = b['booking_date']?.toString() ?? fromDate;
      final dateKey = dRaw.length >= 10 ? dRaw.substring(0, 10) : dRaw;
      final areaStr = (b['area_name']?.toString() ?? '').trim();
      if (areaStr.isNotEmpty) hasAnyArea = true;

      final amt = (b['collection_amount'] as num?)?.toDouble() ??
          double.tryParse(b['collection_amount']?.toString() ?? '') ??
          0.0;
      grandAmount += amt;

      final Map<String, RegisterQtyPair> itemPairs = {};
      final rawItems = b['items'];
      List itemsList = [];
      if (rawItems is List) {
        itemsList = rawItems;
      } else if (rawItems is String && rawItems.isNotEmpty) {
        try {
          final dec = jsonDecode(rawItems);
          if (dec is List) itemsList = dec;
        } catch (_) {}
      }

      for (final raw in itemsList) {
        if (raw is! Map) continue;
        final pid = raw['product_id']?.toString() ?? '';
        if (pid.isEmpty) continue;
        if (!colsById.containsKey(pid)) {
          final pName = raw['product_name']?.toString() ?? 'Item';
          colsById[pid] = RegisterProductCol(
            id: pid,
            name: pName,
            label: pName,
            unit: raw['unit']?.toString() ?? 'Bag',
            packSize: ((raw['pack_size'] as num?)?.toInt() ?? 1).clamp(1, 999999),
            sortOrder: 99999,
          );
        }
        final q = (raw['quantity'] as num?)?.toInt() ??
            int.tryParse(raw['quantity']?.toString() ?? '') ??
            0;
        final l = (raw['loose_quantity'] as num?)?.toInt() ??
            int.tryParse(raw['loose_quantity']?.toString() ?? '') ??
            0;

        final prev = itemPairs[pid];
        itemPairs[pid] = RegisterQtyPair(main: (prev?.main ?? 0) + q, loose: (prev?.loose ?? 0) + l);

        final prevGrand = grandRaw[pid];
        grandRaw[pid] = (
          main: (prevGrand?.main ?? 0) + q,
          loose: (prevGrand?.loose ?? 0) + l,
        );
      }

      groupedByDay.putIfAbsent(dateKey, () => []).add({
        'area_name': areaStr.isNotEmpty ? areaStr : '-',
        'party_name': b['party_name']?.toString() ?? 'Retailer',
        'collection_amount': amt,
        'items': itemPairs,
      });
    }

    final columns = colsById.values.where((col) {
      if (includeZeroItems) return true;
      final raw = grandRaw[col.id];
      return raw != null && (raw.main > 0 || raw.loose > 0);
    }).toList();

    final List<RegisterDaySection> days = [];
    for (final entry in groupedByDay.entries) {
      double dayAmt = 0;
      final Map<String, ({int main, int loose})> dayRaw = {};
      for (final r in entry.value) {
        dayAmt += (r['collection_amount'] as double);
        final items = r['items'] as Map<String, RegisterQtyPair>;
        for (final kv in items.entries) {
          final prev = dayRaw[kv.key];
          dayRaw[kv.key] = (
            main: (prev?.main ?? 0) + kv.value.main,
            loose: (prev?.loose ?? 0) + kv.value.loose,
          );
        }
      }
      final Map<String, RegisterQtyPair> dayTotals = {};
      for (final col in columns) {
        final raw = dayRaw[col.id];
        dayTotals[col.id] = RegisterQtyPair(
          main: raw?.main ?? 0,
          loose: raw?.loose ?? 0,
        ).normalized(col.packSize);
      }
      days.add(RegisterDaySection(
        date: entry.key,
        rows: entry.value,
        totalAmount: dayAmt,
        totals: dayTotals,
      ));
    }

    final Map<String, RegisterQtyPair> grandTotals = {};
    for (final col in columns) {
      final raw = grandRaw[col.id];
      grandTotals[col.id] = RegisterQtyPair(
        main: raw?.main ?? 0,
        loose: raw?.loose ?? 0,
      ).normalized(col.packSize);
    }

    if (format == 'xlsx') {
      return _buildXlsxBytes(
        tenantName: tenantName,
        executiveName: executiveName,
        beatLabel: beatLabel,
        fromDate: fromDate,
        toDate: toDate,
        hasArea: hasAnyArea,
        columns: columns,
        days: days,
        grandAmount: grandAmount,
        grandTotals: grandTotals,
        totalOrders: filtered.length,
      );
    }

    return _buildPdfBytes(
      tenantName: tenantName,
      executiveName: executiveName,
      beatLabel: beatLabel,
      period: period,
      fromDate: fromDate,
      toDate: toDate,
      hasArea: hasAnyArea,
      columns: columns,
      days: days,
      grandAmount: grandAmount,
      grandTotals: grandTotals,
      totalOrders: filtered.length,
      pageMode: pageMode,
    );
  }

  static Future<Uint8List> _buildPdfBytes({
    required String tenantName,
    required String executiveName,
    required String beatLabel,
    required String period,
    required String fromDate,
    required String toDate,
    required bool hasArea,
    required List<RegisterProductCol> columns,
    required List<RegisterDaySection> days,
    required double grandAmount,
    required Map<String, RegisterQtyPair> grandTotals,
    required int totalOrders,
    required String pageMode,
  }) async {
    final doc = pw.Document(title: 'BeatPilot Booking Register');
    final generatedStr = DateFormat('dd-MMM-yyyy HH:mm').format(DateTime.now());

    if (days.isEmpty) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(17),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _pdfHeaderStrip(
                dateLabel: '$fromDate to $toDate',
                beatLabel: beatLabel,
                execName: executiveName,
                orderCount: 0,
              ),
              pw.Container(
                padding: const pw.EdgeInsets.all(28),
                decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500, width: 0.6)),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  'No active bookings found for $fromDate to $toDate.',
                  style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
                ),
              ),
            ],
          ),
        ),
      );
      return doc.save();
    }

    final List<List<RegisterProductCol>> colChunks = [];
    if (columns.isEmpty) {
      colChunks.add([]);
    } else {
      for (int i = 0; i < columns.length; i += 25) {
        colChunks.add(columns.sublist(i, math.min(i + 25, columns.length)));
      }
    }

    const double printableHeightPt = 538.0; // A4 landscape 595pt - 34pt margins - footer

    for (int chunkIdx = 0; chunkIdx < colChunks.length; chunkIdx++) {
      final colSlice = colChunks[chunkIdx];
      final chunkTag = colChunks.length > 1
          ? ' [Items ${chunkIdx * 25 + 1}-${chunkIdx * 25 + colSlice.length}]'
          : '';

      // Group days into pages using auto_pack height estimation or strict 1-per-page
      final List<List<pw.Widget>> pageWidgets = [];
      List<pw.Widget> currentPage = [];
      double usedPt = 0;

      for (final day in days) {
        final double blockPt = 108.0 + (day.rows.length * 16.5);
        if (currentPage.isNotEmpty &&
            (pageMode == 'one_per_page' || (usedPt + blockPt) > printableHeightPt)) {
          pageWidgets.add(currentPage);
          currentPage = [];
          usedPt = 0;
        }
        currentPage.add(
          _pdfDayBlock(
            day: day,
            colSlice: colSlice,
            hasArea: hasArea,
            beatLabel: beatLabel,
            execName: executiveName,
            chunkTag: chunkTag,
          ),
        );
        currentPage.add(pw.SizedBox(height: 10));
        usedPt += blockPt + 10;
      }

      if (days.length > 1) {
        const double summaryPt = 115.0;
        if (currentPage.isNotEmpty && (usedPt + summaryPt) > printableHeightPt) {
          pageWidgets.add(currentPage);
          currentPage = [];
        }
        currentPage.add(
          _pdfGrandSummaryBlock(
            period: period,
            fromDate: fromDate,
            toDate: toDate,
            colSlice: colSlice,
            hasArea: hasArea,
            grandAmount: grandAmount,
            grandTotals: grandTotals,
            totalOrders: totalOrders,
            chunkTag: chunkTag,
          ),
        );
      }

      if (currentPage.isNotEmpty) {
        pageWidgets.add(currentPage);
      }

      for (final widgets in pageWidgets) {
        doc.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4.landscape,
            margin: const pw.EdgeInsets.fromLTRB(17, 17, 17, 22),
            footer: (ctx) => pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'BeatPilot | $tenantName ($fromDate to $toDate)',
                  style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount} | Printed $generatedStr',
                  style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
                ),
              ],
            ),
            build: (_) => widgets,
          ),
        );
      }
    }

    return doc.save();
  }

  static pw.Widget _pdfHeaderStrip({
    required String dateLabel,
    required String beatLabel,
    required String execName,
    required int orderCount,
    String chunkTag = '',
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFE2E8F0),
        border: pw.Border.all(color: PdfColors.blueGrey800, width: 0.7),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Executive: $execName', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
          pw.Text('Beat: $beatLabel', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
          pw.Text('Date: $dateLabel | Orders: $orderCount$chunkTag',
              style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static Map<int, pw.TableColumnWidth> _pdfColWidths(int skuCount, bool hasArea) {
    final double areaPt = hasArea ? 48.0 : 0.0;
    const double amtPt = 44.0;
    final double partyPt = hasArea ? 108.0 : 136.0;
    final double skuPt = skuCount > 0 ? ((807.0 - areaPt - amtPt - partyPt) / skuCount) : 30.0;

    final Map<int, pw.TableColumnWidth> map = {};
    int idx = 0;
    if (hasArea) map[idx++] = pw.FixedColumnWidth(areaPt);
    map[idx++] = const pw.FixedColumnWidth(amtPt);
    map[idx++] = pw.FixedColumnWidth(partyPt);
    for (int i = 0; i < skuCount; i++) {
      map[idx++] = pw.FixedColumnWidth(skuPt);
    }
    return map;
  }

  static pw.Widget _pdfDayBlock({
    required RegisterDaySection day,
    required List<RegisterProductCol> colSlice,
    required bool hasArea,
    required String beatLabel,
    required String execName,
    required String chunkTag,
  }) {
    final dateFmt = DateTime.tryParse(day.date) != null
        ? DateFormat('dd-MMM-yyyy (EEE)').format(DateTime.parse(day.date))
        : day.date;

    final colWidths = _pdfColWidths(colSlice.length, hasArea);
    final rows = <pw.TableRow>[];

    // Header Row
    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1F5F9)),
        children: [
          if (hasArea)
            pw.Container(
              height: 74,
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.all(2),
              child: pw.Text('AREA', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
            ),
          pw.Container(
            height: 74,
            alignment: pw.Alignment.center,
            padding: const pw.EdgeInsets.all(2),
            child: pw.Text('Amount\n(Rs.)',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Container(
            height: 74,
            alignment: pw.Alignment.bottomLeft,
            padding: const pw.EdgeInsets.fromLTRB(4, 2, 2, 4),
            child: pw.Text('Party Name', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
          ),
          ...colSlice.map(
            (prod) => pw.Container(
              height: 74,
              alignment: pw.Alignment.bottomCenter,
              padding: const pw.EdgeInsets.only(bottom: 3, top: 2),
              child: pw.Transform.rotateBox(
                angle: math.pi / 2,
                child: pw.Container(
                  width: 68,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    prod.label,
                    maxLines: 2,
                    style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // Data Rows
    for (int i = 0; i < day.rows.length; i++) {
      final r = day.rows[i];
      final items = r['items'] as Map<String, RegisterQtyPair>;
      final amt = r['collection_amount'] as double;
      rows.add(
        pw.TableRow(
          decoration: i.isOdd ? pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAFC)) : null,
          children: [
            if (hasArea)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                child: pw.Text(
                  r['area_name']?.toString() ?? '-',
                  maxLines: 1,
                  style: const pw.TextStyle(fontSize: 6.5),
                ),
              ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
              child: pw.Text(
                amt > 0 ? formatInrPlain(amt) : '-',
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
              child: pw.Text(
                r['party_name']?.toString() ?? 'Retailer',
                maxLines: 1,
                style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
              ),
            ),
            ...colSlice.map((prod) {
              final pair = items[prod.id] ?? const RegisterQtyPair();
              final txt = pair.format();
              final isLoose = pair.main == 0 && pair.loose > 0;
              return pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                child: pw.Text(
                  txt,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 6.7,
                    fontWeight: pw.FontWeight.bold,
                    color: isLoose ? PdfColor.fromInt(0xFF1D4ED8) : PdfColors.black,
                  ),
                ),
              );
            }),
          ],
        ),
      );
    }

    // Subtotal Row
    rows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFFEF3C7)),
        children: [
          if (hasArea)
            pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Text('Total',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold)),
            ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            child: pw.Text(
              'Rs.${formatInrPlain(day.totalAmount)}',
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            child: pw.Text(
              '${day.rows.length} Parties Total',
              style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          ...colSlice.map((prod) {
            final t = day.totals[prod.id] ?? const RegisterQtyPair();
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 3),
              child: pw.Text(
                t.format(showZero: true),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 6.7, fontWeight: pw.FontWeight.bold),
              ),
            );
          }),
        ],
      ),
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _pdfHeaderStrip(
          dateLabel: dateFmt,
          beatLabel: beatLabel,
          execName: execName,
          orderCount: day.rows.length,
          chunkTag: chunkTag,
        ),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.blueGrey700, width: 0.5),
          columnWidths: colWidths,
          children: rows,
        ),
      ],
    );
  }

  static pw.Widget _pdfGrandSummaryBlock({
    required String period,
    required String fromDate,
    required String toDate,
    required List<RegisterProductCol> colSlice,
    required bool hasArea,
    required double grandAmount,
    required Map<String, RegisterQtyPair> grandTotals,
    required int totalOrders,
    required String chunkTag,
  }) {
    final colWidths = _pdfColWidths(colSlice.length, hasArea);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromInt(0xFFDBEAFE),
            border: pw.Border.all(color: PdfColor.fromInt(0xFF0A2D6B), width: 0.8),
          ),
          child: pw.Text(
            'PERIOD GRAND TOTAL (${period.toUpperCase()}: $fromDate to $toDate)$chunkTag',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF0A2D6B),
            ),
          ),
        ),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColor.fromInt(0xFF0A2D6B), width: 0.7),
          columnWidths: colWidths,
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1F5F9)),
              children: [
                if (hasArea)
                  pw.Container(
                    height: 68,
                    alignment: pw.Alignment.center,
                    child: pw.Text('Summary', style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
                  ),
                pw.Container(
                  height: 68,
                  alignment: pw.Alignment.center,
                  child: pw.Text('Total\n(Rs.)',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold)),
                ),
                pw.Container(
                  height: 68,
                  alignment: pw.Alignment.bottomLeft,
                  padding: const pw.EdgeInsets.fromLTRB(4, 2, 2, 4),
                  child: pw.Text('Item Totals', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                ),
                ...colSlice.map(
                  (prod) => pw.Container(
                    height: 68,
                    alignment: pw.Alignment.bottomCenter,
                    padding: const pw.EdgeInsets.only(bottom: 3, top: 2),
                    child: pw.Transform.rotateBox(
                      angle: math.pi / 2,
                      child: pw.Container(
                        width: 62,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Text(
                          prod.label,
                          maxLines: 2,
                          style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFDBEAFE)),
              children: [
                if (hasArea)
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(3),
                    child: pw.Text('ALL',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                  ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(3),
                  child: pw.Text(
                    'Rs.${formatInrPlain(grandAmount)}',
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(3),
                  child: pw.Text(
                    '$totalOrders Orders Total',
                    style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                ...colSlice.map((prod) {
                  final gt = grandTotals[prod.id] ?? const RegisterQtyPair();
                  return pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                    child: pw.Text(
                      gt.format(showZero: true),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// Minimal valid OOXML (.xlsx) workbook builder using Archive (A4 Landscape, rotated headers, strict string qty preservation).
  static Uint8List _buildXlsxBytes({
    required String tenantName,
    required String executiveName,
    required String beatLabel,
    required String fromDate,
    required String toDate,
    required bool hasArea,
    required List<RegisterProductCol> columns,
    required List<RegisterDaySection> days,
    required double grandAmount,
    required Map<String, RegisterQtyPair> grandTotals,
    required int totalOrders,
  }) {
    String esc(String s) => s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');

    String colLetter(int oneBased) {
      int n = oneBased;
      String res = '';
      while (n > 0) {
        final rem = (n - 1) % 26;
        res = String.fromCharCode(65 + rem) + res;
        n = (n - 1) ~/ 26;
      }
      return res;
    }

    final fixedCols = hasArea ? 3 : 2;
    final totalCols = math.max(1, fixedCols + columns.length);
    final lastCol = colLetter(totalCols);

    final sbRows = StringBuffer();
    final merges = <String>[];
    int rowNum = 1;

    void addRow(List<String> cells, {double? height}) {
      final hAttr = height != null ? ' ht="$height" customHeight="1"' : '';
      sbRows.write('<row r="$rowNum"$hAttr>');
      sbRows.write(cells.join());
      sbRows.write('</row>');
      rowNum++;
    }

    String strCell(int col, int r, String val, {int style = 0}) =>
        '<c r="${colLetter(col)}$r" s="$style" t="inlineStr"><is><t>${esc(val)}</t></is></c>';

    String numCell(int col, int r, double val, {int style = 4}) =>
        '<c r="${colLetter(col)}$r" s="$style"><v>${val.toStringAsFixed(2)}</v></c>';

    String formulaCell(int col, int r, String formula, {int style = 6}) =>
        '<c r="${colLetter(col)}$r" s="$style"><f>$formula</f></c>';

    // Title
    addRow([strCell(1, rowNum, '$tenantName — Booking & Collection Register ($fromDate to $toDate)', style: 1)]);
    merges.add('A1:${lastCol}1');
    addRow([strCell(1, rowNum, 'Executive: $executiveName  |  Beat: $beatLabel  |  Orders: $totalOrders', style: 0)]);
    merges.add('A2:${lastCol}2');
    rowNum++; // blank row 3

    if (days.isEmpty) {
      addRow([strCell(1, rowNum, 'No active bookings found for selected period.', style: 0)]);
    } else {
      final dayTotalRefs = <String>[];
      final amtColIdx = hasArea ? 2 : 1;
      final amtLetter = colLetter(amtColIdx);
      final partyColIdx = hasArea ? 3 : 2;

      for (final day in days) {
        addRow([strCell(1, rowNum, 'Date: ${day.date}  |  Beat: $beatLabel  |  Executive: $executiveName', style: 2)]);
        merges.add('A${rowNum - 1}:$lastCol${rowNum - 1}');

        // Rotated Headers
        final headerCells = <String>[];
        int c = 1;
        if (hasArea) headerCells.add(strCell(c++, rowNum, 'AREA', style: 2));
        headerCells.add(strCell(c++, rowNum, 'Amount (INR)', style: 2));
        headerCells.add(strCell(c++, rowNum, 'Party Name', style: 2));
        for (final p in columns) {
          headerCells.add(strCell(c++, rowNum, p.label, style: 3));
        }
        addRow(headerCells, height: 82);

        final firstDataRow = rowNum;
        for (final r in day.rows) {
          final cells = <String>[];
          int cc = 1;
          if (hasArea) cells.add(strCell(cc++, rowNum, r['area_name']?.toString() ?? '-', style: 0));
          cells.add(numCell(cc++, rowNum, r['collection_amount'] as double, style: 4));
          cells.add(strCell(cc++, rowNum, r['party_name']?.toString() ?? 'Retailer', style: 0));

          final items = r['items'] as Map<String, RegisterQtyPair>;
          for (final p in columns) {
            final qTxt = (items[p.id] ?? const RegisterQtyPair()).format();
            if (qTxt.isNotEmpty) {
              cells.add(strCell(cc, rowNum, qTxt, style: 5));
            }
            cc++;
          }
          addRow(cells);
        }
        final lastDataRow = rowNum - 1;

        // Day Subtotal Row
        dayTotalRefs.add('$amtLetter$rowNum');
        final subCells = <String>[];
        if (hasArea) subCells.add(strCell(1, rowNum, 'Day Total', style: 6));
        subCells.add(formulaCell(amtColIdx, rowNum, 'SUM($amtLetter$firstDataRow:$amtLetter$lastDataRow)', style: 6));
        subCells.add(strCell(partyColIdx, rowNum, '${day.rows.length} Parties Total', style: 6));
        int sc = fixedCols + 1;
        for (final p in columns) {
          final t = day.totals[p.id] ?? const RegisterQtyPair();
          subCells.add(strCell(sc++, rowNum, t.format(showZero: true), style: 6));
        }
        addRow(subCells);
        rowNum++;
      }

      if (days.length > 1) {
        final gCells = <String>[];
        if (hasArea) gCells.add(strCell(1, rowNum, 'GRAND TOTAL', style: 7));
        gCells.add(formulaCell(amtColIdx, rowNum, 'SUM(${dayTotalRefs.join(',')})', style: 7));
        gCells.add(strCell(partyColIdx, rowNum, 'Period Grand Total ($totalOrders Orders)', style: 7));
        int gc = fixedCols + 1;
        for (final p in columns) {
          final gt = grandTotals[p.id] ?? const RegisterQtyPair();
          gCells.add(strCell(gc++, rowNum, gt.format(showZero: true), style: 7));
        }
        addRow(gCells);
      }
    }

    // Col widths XML
    final sbCols = StringBuffer('<cols>');
    int cw = 1;
    if (hasArea) sbCols.write('<col min="$cw" max="${cw++}" width="14" customWidth="1"/>');
    sbCols.write('<col min="$cw" max="${cw++}" width="13" customWidth="1"/>');
    sbCols.write('<col min="$cw" max="${cw++}" width="26" customWidth="1"/>');
    for (int i = 0; i < columns.length; i++) {
      sbCols.write('<col min="$cw" max="${cw++}" width="8" customWidth="1"/>');
    }
    sbCols.write('</cols>');

    final mergeXml = merges.isEmpty
        ? ''
        : '<mergeCells count="${merges.length}">${merges.map((m) => '<mergeCell ref="$m"/>').join()}</mergeCells>';

    final sheetXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetProperties><pageSetUpPr fitToPage="1"/></sheetProperties>
  $sbCols
  <sheetData>$sbRows</sheetData>
  $mergeXml
  <pageMargins left="0.25" right="0.25" top="0.3" bottom="0.3" header="0.2" footer="0.2"/>
  <pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>
</worksheet>''';

    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
</Types>''';

    const rootRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>''';

    const workbookXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets><sheet name="Booking Register" sheetId="1" r:id="rId1"/></sheets>
</workbook>''';

    const wbRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>''';

    const stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="1"><numFmt numFmtId="164" formatCode="₹#,##0.00"/></numFmts>
  <fonts count="3">
    <font><sz val="9"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FF0A2D6B"/><name val="Calibri"/></font>
    <font><b/><sz val="9"/><color rgb="FF0F172A"/><name val="Calibri"/></font>
  </fonts>
  <fills count="5">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFE2E8F0"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFFEF3C7"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFDBEAFE"/></patternFill></fill>
  </fills>
  <borders count="2">
    <border/>
    <border><left style="thin"/><right style="thin"/><top style="thin"/><bottom style="thin"/></border>
  </borders>
  <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
  <cellXfs count="8">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="1" applyBorder="1"/>
    <xf numFmtId="0" fontId="1" fillId="0" borderId="0" applyFont="1"/>
    <xf numFmtId="0" fontId="2" fillId="2" borderId="1" applyFont="1" applyFill="1" applyBorder="1"/>
    <xf numFmtId="0" fontId="2" fillId="2" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="bottom" textRotation="90" wrapText="1"/></xf>
    <xf numFmtId="164" fontId="0" fillId="0" borderId="1" applyNumberFormat="1" applyBorder="1"/>
    <xf numFmtId="0" fontId="2" fillId="0" borderId="1" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center"/></xf>
    <xf numFmtId="164" fontId="2" fillId="3" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="center"/></xf>
    <xf numFmtId="164" fontId="1" fillId="4" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="center"/></xf>
  </cellXfs>
</styleSheet>''';

    final archive = Archive();
    void addXml(String path, String xml) {
      final bytes = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    addXml('[Content_Types].xml', contentTypesXml);
    addXml('_rels/.rels', rootRelsXml);
    addXml('xl/workbook.xml', workbookXml);
    addXml('xl/_rels/workbook.xml.rels', wbRelsXml);
    addXml('xl/styles.xml', stylesXml);
    addXml('xl/worksheets/sheet1.xml', sheetXml);

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  /// Write exported bytes to temporary file and trigger Android/iOS Share Sheet (WhatsApp, Mail, Drive, etc.).
  static Future<void> shareBytes({
    required Uint8List bytes,
    required String fileName,
    required String format,
    required String subject,
  }) async {
    final tmpDir = await getTemporaryDirectory();
    final file = File('${tmpDir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    final mime = format == 'xlsx'
        ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        : 'application/pdf';

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mime, name: fileName)],
        subject: subject,
        text: subject,
      ),
    );
  }

  /// Save exported bytes via Android SAF / Downloads dialog (zero storage permissions needed).
  static Future<String?> saveBytesToDevice({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Booking Register',
      fileName: fileName,
      bytes: bytes,
    );
    return path;
  }
}
