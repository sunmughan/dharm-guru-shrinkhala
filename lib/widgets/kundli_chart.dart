import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/design_tokens.dart';
import '../models/kundli.dart';

/// Authentic North Indian square Kundli chart.
///
/// Geometry:
/// - Outer square with 2 main diagonals (corner-to-corner) and an inner
///   diamond connecting the 4 side midpoints.
/// - Clipped cleanly inside rounded borders so no diagonal line ever protrudes.
/// - 12 Bhavas run anticlockwise from Bhava 1 (top-center diamond).
class KundliChart extends StatelessWidget {
  const KundliChart({
    super.key,
    required this.birth,
    required this.planets,
    required this.lagna,
  });

  final BirthDetails birth;
  final List<PlanetDetail> planets;
  final String lagna;

  static const List<String> _rashiOrder = <String>[
    'Mesha',
    'Vrishabha',
    'Mithuna',
    'Karka',
    'Simha',
    'Kanya',
    'Tula',
    'Vrishchika',
    'Dhanu',
    'Makara',
    'Kumbha',
    'Meena',
  ];

  /// Normalized (x, y) centroids for Bhavas 1..12 in a North Indian diamond.
  static const Map<int, Offset> _bhavaCenters = <int, Offset>{
    1: Offset(0.50, 0.25),
    2: Offset(0.25, 0.12),
    3: Offset(0.12, 0.25),
    4: Offset(0.25, 0.50),
    5: Offset(0.12, 0.75),
    6: Offset(0.25, 0.88),
    7: Offset(0.50, 0.75),
    8: Offset(0.75, 0.88),
    9: Offset(0.88, 0.75),
    10: Offset(0.75, 0.50),
    11: Offset(0.88, 0.25),
    12: Offset(0.75, 0.12),
  };

  int _rashiNumForBhava(int bhava) {
    final int lagnaIndex = _rashiOrder.indexOf(lagna);
    final int start = lagnaIndex < 0 ? 11 : lagnaIndex;
    return ((start + bhava - 1) % 12) + 1;
  }

  List<String> _planetsInBhava(int bhava) {
    final List<String> found = <String>[];
    if (bhava == 1) {
      found.add('As');
    }
    for (final PlanetDetail planet in planets) {
      if (planet.bhava == 'Bhava $bhava') {
        final String? abbr = kPlanetAbbreviations[planet.name];
        if (abbr != null) {
          found.add(planet.isRetrograde && planet.name != 'Rahu' && planet.name != 'Ketu'
              ? '$abbr*'
              : abbr);
        }
      }
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final Color lineColor = AppColors.resolve(
      context,
      AppColors.cosmicIndigo,
      AppColorsDark.ink,
    );
    final Color bgColor = AppColors.resolve(
      context,
      AppColors.cardWhite,
      AppColorsDark.surface,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints outer) {
        final double maxW =
            outer.hasBoundedWidth ? outer.maxWidth : 360.0;
        final double chartSide = outer.hasBoundedHeight
            ? math.min(maxW, math.max(160.0, outer.maxHeight - 68.0))
            : math.min(maxW, 480.0);
        final double boxW = chartSide * 0.24;
        final double boxH = chartSide * 0.19;
        final double rashiFont = (chartSide * 0.030).clamp(9.0, 13.0);
        final double planetFont = (chartSide * 0.032).clamp(9.5, 14.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      birth.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.themed(
                        context,
                        AppTextStyles.listTitle,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.resolve(
                        context,
                        AppColors.softSaffron,
                        AppColorsDark.surface2,
                      ),
                      borderRadius: BorderRadius.circular(
                        AppSpacing.pillRadius,
                      ),
                      border: Border.all(color: AppColors.line2),
                    ),
                    child: Text(
                      'Lagna $lagna',
                      style: AppTextStyles.themed(
                        context,
                        AppTextStyles.caption.copyWith(
                          color: AppColors.saffron2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: chartSide,
              height: chartSide,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(AppSpacing.chartRadius),
                  border: Border.all(color: lineColor, width: 1.5),
                ),
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _NorthIndianDiamondPainter(
                          lineColor: lineColor,
                          lagnaTint: AppColors.saffron.withValues(alpha: 0.07),
                        ),
                      ),
                    ),
                    for (int bhava = 1; bhava <= 12; bhava++)
                      Positioned(
                        left: _bhavaCenters[bhava]!.dx * chartSide - boxW / 2,
                        top: _bhavaCenters[bhava]!.dy * chartSide - boxH / 2,
                        width: boxW,
                        height: boxH,
                        child: _BhavaCell(
                          rashiNumber: _rashiNumForBhava(bhava),
                          planets: _planetsInBhava(bhava),
                          isLagna: bhava == 1,
                          rashiFont: rashiFont,
                          planetFont: planetFont,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                '${birth.dateOfBirth} • ${birth.placeOfBirth}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.themed(context, AppTextStyles.caption),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BhavaCell extends StatelessWidget {
  const _BhavaCell({
    required this.rashiNumber,
    required this.planets,
    required this.isLagna,
    required this.rashiFont,
    required this.planetFont,
  });

  final int rashiNumber;
  final List<String> planets;
  final bool isLagna;
  final double rashiFont;
  final double planetFont;

  @override
  Widget build(BuildContext context) {
    final List<String> shown =
        planets.length > 4 ? planets.sublist(0, 4) : planets;
    final int overflow = planets.length - shown.length;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          isLagna ? '$rashiNumber · Lg' : '$rashiNumber',
          maxLines: 1,
          style: AppTextStyles.themed(
            context,
            AppTextStyles.caption.copyWith(
              fontSize: rashiFont,
              color: isLagna ? AppColors.saffron2 : AppColors.ink3,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (shown.isNotEmpty) ...<Widget>[
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 3,
            runSpacing: 1,
            children: shown.map((String abbr) {
              return Text(
                abbr,
                style: AppTextStyles.themed(
                  context,
                  AppTextStyles.chartPlanet.copyWith(
                    fontSize: planetFont,
                    color: abbr == 'As'
                        ? AppColors.saffron2
                        : AppColors.deepInk,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        if (overflow > 0)
          Text(
            '+$overflow',
            style: AppTextStyles.themed(
              context,
              AppTextStyles.caption.copyWith(fontSize: rashiFont - 1),
            ),
          ),
      ],
    );
  }
}

class _NorthIndianDiamondPainter extends CustomPainter {
  _NorthIndianDiamondPainter({
    required this.lineColor,
    required this.lagnaTint,
  });

  final Color lineColor;
  final Color lagnaTint;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Subtle highlight for House 1 (Lagna top-center diamond).
    final Path lagnaDiamond = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w * 0.75, h * 0.25)
      ..lineTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.25, h * 0.25)
      ..close();
    canvas.drawPath(
      lagnaDiamond,
      Paint()
        ..color = lagnaTint
        ..style = PaintingStyle.fill,
    );

    final Paint paint = Paint()
      ..color = lineColor.withValues(alpha: 0.85)
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.butt
      ..style = PaintingStyle.stroke;

    // Two main diagonals (strictly corner-to-corner inside clipped rect).
    canvas.drawLine(Offset.zero, Offset(w, h), paint);
    canvas.drawLine(Offset(w, 0), Offset(0, h), paint);

    // Authentic North Indian inner diamond connecting the 4 side midpoints.
    final Path innerDiamond = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w, h * 0.5)
      ..lineTo(w * 0.5, h)
      ..lineTo(0, h * 0.5)
      ..close();
    canvas.drawPath(innerDiamond, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NorthIndianDiamondPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.lagnaTint != lagnaTint;
}
