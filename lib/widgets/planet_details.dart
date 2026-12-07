import 'package:flutter/material.dart';

import '../core/theme/design_tokens.dart';
import '../models/kundli.dart';
import '../services/astro.dart';

/// Authentic astronomical/Vedic symbols & sacred colors for the 9 Navagrahas.
class PlanetBadge extends StatelessWidget {
  const PlanetBadge({super.key, required this.planetName, this.size = 34});

  final String planetName;
  final double size;

  static const Map<String, String> symbols = <String, String>{
    'Sun': '☉',
    'Moon': '☽',
    'Mars': '♂',
    'Mercury': '☿',
    'Jupiter': '♃',
    'Venus': '♀',
    'Saturn': '♄',
    'Rahu': '☊',
    'Ketu': '☋',
  };

  static const Map<String, Color> colors = <String, Color>{
    'Sun': Color(0xFFD96C00),
    'Moon': Color(0xFF3B6EA5),
    'Mars': Color(0xFFC62828),
    'Mercury': Color(0xFF2E7D32),
    'Jupiter': Color(0xFFB8860B),
    'Venus': Color(0xFFAD1457),
    'Saturn': Color(0xFF3949AB),
    'Rahu': Color(0xFF5E35B1),
    'Ketu': Color(0xFF6D4C41),
  };

  @override
  Widget build(BuildContext context) {
    final Color tint = colors[planetName] ?? AppColors.saffron2;
    final String glyph = symbols[planetName] ??
        (kPlanetAbbreviations[planetName] ?? planetName.substring(0, 1));
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(color: tint.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Text(
        glyph,
        style: TextStyle(
          fontSize: size * 0.50,
          fontWeight: FontWeight.w700,
          color: tint,
          height: 1.0,
        ),
      ),
    );
  }
}

/// Planet details table with degrees, rashi, bhava and swami.
/// Renders the kundli it is given, calculated by the engine.
class PlanetDetails extends StatelessWidget {
  const PlanetDetails({
    super.key,
    required this.planets,
    required this.lagna,
    required this.rashi,
    required this.nakshatra,
  });

  final List<PlanetDetail> planets;
  final String lagna;
  final String rashi;
  final String nakshatra;

  @override
  Widget build(BuildContext context) {
    final int lagnaIndex = kRashis.indexOf(lagna);
    final int rashiIndex = kRashis.indexOf(rashi);
    final int nakshatraIndex = kNakshatras.indexOf(nakshatra);
    final String lagnaLord = lagnaIndex < 0
        ? 'Jupiter'
        : kRashiLords[lagnaIndex];
    final String rashiLord = rashiIndex < 0
        ? 'Mercury'
        : kRashiLords[rashiIndex];
    final String nakshatraLord = nakshatraIndex < 0
        ? 'Moon'
        : kNakshatraLords[nakshatraIndex];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Card(
          clipBehavior: Clip.antiAlias,
          child: Table(
            columnWidths: const <int, TableColumnWidth>{
              0: FlexColumnWidth(3),
              1: FlexColumnWidth(3),
              2: FlexColumnWidth(2),
              3: FlexColumnWidth(3),
            },
            border: TableBorder(
              horizontalInside: BorderSide(
                color: AppColors.resolve(
                  context,
                  AppColors.line,
                  AppColorsDark.line,
                ),
                width: 1,
              ),
            ),
            children: <TableRow>[
              _headerRow(context),
              ...planets.map(
                (PlanetDetail planet) => _planetRow(context, planet),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Swami notes',
                  style: AppTextStyles.themed(context, AppTextStyles.cardTitle),
                ),
                const SizedBox(height: AppSpacing.space3),
                _swamiRow(
                  context,
                  'Lagna swami',
                  'Lagna swami is $lagnaLord.',
                ),
                const SizedBox(height: AppSpacing.space3),
                _swamiRow(
                  context,
                  'Rashi swami',
                  'Rashi swami is $rashiLord.',
                ),
                const SizedBox(height: AppSpacing.space3),
                _swamiRow(
                  context,
                  'Nakshatra swami',
                  'Nakshatra swami is $nakshatraLord.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  TableRow _headerRow(BuildContext context) {
    return TableRow(
      children: <Widget>[
        _headerCell(context, 'Planet', TextAlign.left),
        _headerCell(context, 'Rashi', TextAlign.left),
        _headerCell(context, 'Bhava', TextAlign.center),
        _headerCell(context, 'Degree', TextAlign.right),
      ],
    );
  }

  Widget _headerCell(BuildContext context, String label, TextAlign align) {
    return Container(
      color: AppColors.resolve(
        context,
        AppColors.surface2,
        AppColorsDark.surface2,
      ),
      height: 40,
      alignment: align == TextAlign.center
          ? Alignment.center
          : align == TextAlign.right
              ? Alignment.centerRight
              : Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space3,
      ),
      child: Text(label, style: AppTextStyles.themed(context, AppTextStyles.caption)),
    );
  }

  TableRow _planetRow(BuildContext context, PlanetDetail planet) {
    return TableRow(
      children: <Widget>[
        _bodyCell(
          Row(
            children: <Widget>[
              PlanetBadge(planetName: planet.name, size: 26),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  planet.name,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.themed(context, AppTextStyles.listTitle)
                      .copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
          Alignment.centerLeft,
        ),
        _bodyCell(
          Text(planet.rashi, style: AppTextStyles.themed(context, AppTextStyles.body)),
          Alignment.centerLeft,
        ),
        _bodyCell(
          Text(
            planet.bhava,
            style: AppTextStyles.themed(context, AppTextStyles.body),
            textAlign: TextAlign.center,
          ),
          Alignment.center,
        ),
        _bodyCell(
          Semantics(
            label: _spokenDegree(planet.degree),
            child: Text(
              planet.degree,
              style: AppTextStyles.themed(context, AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w600,
              )),
              textAlign: TextAlign.right,
            ),
          ),
          Alignment.centerRight,
        ),
      ],
    );
  }

  Widget _bodyCell(Widget child, Alignment alignment) {
    return Container(
      height: 52,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space3,
      ),
      child: child,
    );
  }

  Widget _swamiRow(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTextStyles.themed(context, AppTextStyles.caption)),
        Text(value, style: AppTextStyles.themed(context, AppTextStyles.body)),
      ],
    );
  }

  String _spokenDegree(String degree) {
    return degree
        .replaceAll('°', ' degrees')
        .replaceAll('′', ' minutes');
  }
}
