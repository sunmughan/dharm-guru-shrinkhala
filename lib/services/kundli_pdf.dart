import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/kundli.dart';
import 'astro.dart';
import 'kundli_report.dart';

/// Fonts embedded in every report. Roboto Regular and Bold live
/// in assets/fonts, Apache 2.0, see assets/fonts/NOTE.md.
class KundliPdfFonts {
  const KundliPdfFonts({
    required this.regular,
    required this.bold,
  });

  final pw.Font regular;
  final pw.Font bold;

  static Future<KundliPdfFonts> load() async {
    final ByteData regularData =
        await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
    final ByteData boldData =
        await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
    return KundliPdfFonts.fromBytes(
      regularData.buffer.asUint8List(),
      boldData.buffer.asUint8List(),
    );
  }

  factory KundliPdfFonts.fromBytes(
    Uint8List regularBytes,
    Uint8List boldBytes,
  ) {
    return KundliPdfFonts(
      regular: pw.Font.ttf(ByteData.sublistView(regularBytes)),
      bold: pw.Font.ttf(ByteData.sublistView(boldBytes)),
    );
  }

  factory KundliPdfFonts.single(Uint8List bytes) {
    final pw.Font font = pw.Font.ttf(ByteData.sublistView(bytes));
    return KundliPdfFonts(regular: font, bold: font);
  }
}

/// Kundli PDF report, built from KundliReportData with a branded header
/// (Dharm Guru Shrinkhala on the left, Astrologer Hans Ojha on the right),
/// an authentic North Indian diamond chart, and styled planetary tables.
class KundliPdfBuilder {
  KundliPdfBuilder._();

  static const PdfColor _indigo = PdfColor(0.102, 0.078, 0.200); // #1A1433
  static const PdfColor _saffron = PdfColor(0.851, 0.424, 0.000); // #D96C00
  static const PdfColor _gold = PdfColor(0.788, 0.604, 0.180); // #C99A2E
  static const PdfColor _cream = PdfColor(1.000, 0.973, 0.914); // #FFF8E9
  static const PdfColor _border = PdfColor(0.863, 0.769, 0.604); // #DCC49A
  static const PdfColor _muted = PdfColor(0.357, 0.290, 0.227); // #5B4A3A

  static const String _astrologerName = 'Hans Ojha';
  static const String _astrologerDesignation =
      'Vedic Astrologer & Kundli Specialist';
  static const String _astrologerPhone = '+91 9303849941';

  static Future<Uint8List> build(
    KundliReportData data, {
    KundliPdfFonts? fonts,
    bool compress = true,
  }) async {
    final pw.Font regular = fonts?.regular ?? pw.Font.helvetica();
    final pw.Font bold = fonts?.bold ?? pw.Font.helveticaBold();

    pw.TextStyle headStyle(double size, {PdfColor? color}) => pw.TextStyle(
          font: bold,
          fontSize: size,
          color: color ?? _indigo,
        );
    pw.TextStyle bodyStyle(double size, {PdfColor? color}) => pw.TextStyle(
          font: regular,
          fontSize: size,
          color: color ?? PdfColors.black,
        );

    final pw.Document doc = pw.Document(compress: compress);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
        header: (pw.Context context) {
          return pw.Column(
            children: <pw.Widget>[
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const pw.BoxDecoration(
                  color: _indigo,
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: <pw.Widget>[
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: <pw.Widget>[
                        pw.Text(
                          'Dharm Guru Shrinkhala',
                          style: headStyle(15, color: _gold),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Birth Kundli Report  •  ${data.chartKind}',
                          style: bodyStyle(9.5, color: PdfColors.white),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: <pw.Widget>[
                        pw.Text(
                          'Astrologer: $_astrologerName',
                          style: headStyle(10.5, color: PdfColors.white),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          _astrologerDesignation,
                          style: bodyStyle(8.5, color: _gold),
                        ),
                        pw.Text(
                          'Phone: $_astrologerPhone',
                          style: bodyStyle(8.5, color: PdfColors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(height: 2, color: _gold),
              pw.SizedBox(height: 10),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Column(
            children: <pw.Widget>[
              pw.Divider(color: _border, thickness: 0.6),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Text(
                    'Dharm Guru Shrinkhala  •  Generated ${data.generatedLabel}',
                    style: bodyStyle(8, color: _muted),
                  ),
                  pw.Text(
                    'Page ${context.pageNumber} of ${context.pagesCount}',
                    style: bodyStyle(8, color: _muted),
                  ),
                ],
              ),
            ],
          );
        },
        build: (pw.Context context) {
          return <pw.Widget>[
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _cream,
                border: pw.Border.all(color: _border, width: 0.8),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Text(data.birth.name, style: headStyle(18)),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        '${data.birth.dateOfBirth}  •  ${data.timeLabel}  •  ${data.birth.placeOfBirth}',
                        style: bodyStyle(9.5, color: _muted),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: const pw.BoxDecoration(
                      color: _saffron,
                      borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                    ),
                    child: pw.Text(
                      'Lagna: ${data.kundli.lagna}',
                      style: headStyle(9.5, color: PdfColors.white),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Expanded(
                  flex: 5,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      _sectionTitle('Birth Details', headStyle(12)),
                      _kvTable(
                        <List<String>>[
                          <String>['Lagna', '${data.kundli.lagna} (${data.kundli.lagnaDegree})'],
                          <String>['Moon Rashi', data.birth.rashi],
                          <String>['Nakshatra', data.birth.nakshatra],
                          <String>['Tithi at Birth', data.birth.tithiAtBirth],
                        ],
                        bodyStyle(9),
                        headStyle(9),
                      ),
                      pw.SizedBox(height: 12),
                      _sectionTitle('Calculation Setup', headStyle(12)),
                      _kvTable(data.configRows, bodyStyle(8.5), headStyle(8.5)),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: <pw.Widget>[
                    _sectionTitle(
                      'North Indian Chart (${data.chartKind})',
                      headStyle(11.5),
                    ),
                    pw.SizedBox(height: 4),
                    _northIndianChart(data, regular, bold),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            _sectionTitle('Planetary Positions', headStyle(12.5)),
            pw.SizedBox(height: 4),
            _planetTable(data, bodyStyle(9), headStyle(9, color: PdfColors.white)),
            pw.SizedBox(height: 14),
            _sectionTitle('Planetary Summary', headStyle(12.5)),
            pw.SizedBox(height: 4),
            ...data.planetLines.map(
              (String line) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text('•  $line', style: bodyStyle(9.5)),
              ),
            ),
          ];
        },
      ),
    );
    return doc.save();
  }

  static pw.Widget _sectionTitle(String text, pw.TextStyle style) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Text(text, style: style),
    );
  }

  static pw.Widget _kvTable(
    List<List<String>> rows,
    pw.TextStyle bodyStyle,
    pw.TextStyle headStyle,
  ) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.6),
      columnWidths: <int, pw.TableColumnWidth>{
        0: const pw.FixedColumnWidth(96),
        1: const pw.FlexColumnWidth(),
      },
      children: rows
          .map(
            (List<String> row) => pw.TableRow(
              decoration: const pw.BoxDecoration(color: _cream),
              children: <pw.Widget>[
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: pw.Text(row[0], style: headStyle),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: pw.Text(row[1], style: bodyStyle),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  /// Authentic North Indian diamond chart drawn with vector lines & centroids.
  static pw.Widget _northIndianChart(
    KundliReportData data,
    pw.Font regular,
    pw.Font bold,
  ) {
    const double chartSize = 216.0;
    final int lagnaIndex = kRashis.indexOf(data.kundli.lagna);
    final int start = lagnaIndex < 0 ? 11 : lagnaIndex;

    int rashiNumForBhava(int bhava) => ((start + bhava - 1) % 12) + 1;

    List<String> planetsInBhava(int bhava) {
      final List<String> found = <String>[];
      if (bhava == 1) found.add('As');
      for (final PlanetDetail planet in data.kundli.planets) {
        if (planet.bhava == 'Bhava $bhava') {
          final String? abbr = kPlanetAbbreviations[planet.name];
          if (abbr != null) {
            found.add(
              planet.isRetrograde &&
                      planet.name != 'Rahu' &&
                      planet.name != 'Ketu'
                  ? '$abbr*'
                  : abbr,
            );
          }
        }
      }
      return found;
    }

    const Map<int, List<double>> centers = <int, List<double>>{
      1: <double>[0.50, 0.25],
      2: <double>[0.25, 0.12],
      3: <double>[0.12, 0.25],
      4: <double>[0.25, 0.50],
      5: <double>[0.12, 0.75],
      6: <double>[0.25, 0.88],
      7: <double>[0.50, 0.75],
      8: <double>[0.75, 0.88],
      9: <double>[0.88, 0.75],
      10: <double>[0.75, 0.50],
      11: <double>[0.88, 0.25],
      12: <double>[0.75, 0.12],
    };

    const double boxW = 54.0;
    const double boxH = 42.0;

    return pw.Container(
      width: chartSize,
      height: chartSize,
      decoration: pw.BoxDecoration(
        color: _cream,
        border: pw.Border.all(color: _indigo, width: 1.2),
      ),
      child: pw.Stack(
        children: <pw.Widget>[
          pw.CustomPaint(
            size: const PdfPoint(chartSize, chartSize),
            painter: (PdfGraphics canvas, PdfPoint size) {
              final double w = size.x;
              final double h = size.y;
              canvas
                ..setStrokeColor(_indigo)
                ..setLineWidth(0.9)
                ..drawLine(0, 0, w, h)
                ..strokePath()
                ..drawLine(0, h, w, 0)
                ..strokePath()
                ..moveTo(w * 0.5, 0)
                ..lineTo(w, h * 0.5)
                ..lineTo(w * 0.5, h)
                ..lineTo(0, h * 0.5)
                ..closePath()
                ..strokePath();
            },
          ),
          for (int bhava = 1; bhava <= 12; bhava++)
            pw.Positioned(
              left: centers[bhava]![0] * chartSize - boxW / 2,
              top: centers[bhava]![1] * chartSize - boxH / 2,
              child: pw.Container(
                width: boxW,
                height: boxH,
                alignment: pw.Alignment.center,
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: <pw.Widget>[
                    pw.Text(
                      bhava == 1
                          ? '${rashiNumForBhava(bhava)} · Lg'
                          : '${rashiNumForBhava(bhava)}',
                      style: pw.TextStyle(
                        font: bold,
                        fontSize: 7.5,
                        color: bhava == 1 ? _saffron : _muted,
                      ),
                    ),
                    if (planetsInBhava(bhava).isNotEmpty)
                      pw.Text(
                        planetsInBhava(bhava).join(' '),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          font: bold,
                          fontSize: 8,
                          color: _indigo,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _planetTable(
    KundliReportData data,
    pw.TextStyle bodyStyle,
    pw.TextStyle headStyle,
  ) {
    return pw.TableHelper.fromTextArray(
      headers: <String>['Planet', 'Rashi', 'Bhava', 'Degree', 'Lord'],
      data: data.kundli.planets.map((PlanetDetail p) {
        final String tag = p.isRetrograde && p.name != 'Rahu' && p.name != 'Ketu'
            ? ' (R)'
            : p.isCombust
                ? ' (C)'
                : '';
        return <String>[
          '${p.name}$tag',
          p.rashi,
          p.bhava,
          p.degree,
          p.swami,
        ];
      }).toList(),
      headerStyle: headStyle,
      cellStyle: bodyStyle,
      border: pw.TableBorder.all(color: _border, width: 0.6),
      headerDecoration: const pw.BoxDecoration(color: _indigo),
      oddRowDecoration: const pw.BoxDecoration(color: _cream),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    );
  }
}
