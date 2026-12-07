import 'astro.dart';
import 'firestore_service.dart';

/// Active calculation & feature configuration published by the Admin app
/// in the `calc_configs` Firestore collection (`status == 'active'`).
class ActiveCalcConfig {
  const ActiveCalcConfig({
    this.version = '1.0.0',
    this.ayanamsha = AyanamshaMode.lahiri,
    this.nodeMode = NodeMode.mean,
    this.houseSystem = 'wholeSign',
    this.ephemeris = 'vsop87',
    this.enableJaimini = true,
    this.enableKp = true,
    this.enableLalKitab = true,
    this.enableWestern = true,
    this.showRetrogradeCombust = true,
    this.enableOfflineCities = true,
    this.enablePdfExport = true,
  });

  static const ActiveCalcConfig defaults = ActiveCalcConfig();

  final String version;
  final AyanamshaMode ayanamsha;
  final NodeMode nodeMode;
  final String houseSystem;
  final String ephemeris;
  final bool enableJaimini;
  final bool enableKp;
  final bool enableLalKitab;
  final bool enableWestern;
  final bool showRetrogradeCombust;
  final bool enableOfflineCities;
  final bool enablePdfExport;

  factory ActiveCalcConfig.fromMap(Map<String, dynamic> doc) {
    final String ayanStr = (doc['ayanamsha'] as String? ?? 'Lahiri').toLowerCase();
    final AyanamshaMode ayan = switch (ayanStr) {
      'raman' => AyanamshaMode.raman,
      'kp' || 'krishnamurti' => AyanamshaMode.krishnamurti,
      _ => AyanamshaMode.lahiri,
    };
    final String nodeStr = (doc['nodeMode'] as String? ?? 'Mean').toLowerCase();
    final NodeMode node =
        nodeStr.contains('true') ? NodeMode.trueNode : NodeMode.mean;
    final String houseStr =
        (doc['houseSystem'] as String? ?? 'Whole Sign').toLowerCase();
    final String house = houseStr.contains('placidus')
        ? 'placidus'
        : houseStr.contains('equal')
            ? 'equal'
            : 'wholeSign';
    final String ephemStr =
        (doc['ephemeris'] as String? ?? 'VSOP87').toLowerCase();
    final String ephem = ephemStr.contains('schlyter') ? 'schlyter' : 'vsop87';

    return ActiveCalcConfig(
      version: doc['version'] as String? ?? '1.0.0',
      ayanamsha: ayan,
      nodeMode: node,
      houseSystem: house,
      ephemeris: ephem,
      enableJaimini: doc['enableJaimini'] as bool? ?? true,
      enableKp: doc['enableKp'] as bool? ?? true,
      enableLalKitab: doc['enableLalKitab'] as bool? ?? true,
      enableWestern: doc['enableWestern'] as bool? ?? true,
      showRetrogradeCombust: doc['showRetrogradeCombust'] as bool? ?? true,
      enableOfflineCities: doc['enableOfflineCities'] as bool? ?? true,
      enablePdfExport: doc['enablePdfExport'] as bool? ?? true,
    );
  }
}

class CalcConfigResolver {
  CalcConfigResolver._();

  static ActiveCalcConfig _current = ActiveCalcConfig.defaults;
  static ActiveCalcConfig get current => _current;

  /// Streams the active `calc_configs` document from Firestore, falling back
  /// safely to [ActiveCalcConfig.defaults] when Firestore is unavailable or
  /// no active version has been published yet.
  static Stream<ActiveCalcConfig> watchActive(FirestoreService? firestore) {
    if (firestore == null) {
      return Stream<ActiveCalcConfig>.value(ActiveCalcConfig.defaults);
    }
    try {
      return firestore.watchDocs('calc_configs').map((
        List<Map<String, dynamic>> docs,
      ) {
        final Map<String, dynamic>? active = docs
            .cast<Map<String, dynamic>?>()
            .firstWhere(
              (Map<String, dynamic>? d) => d?['status'] == 'active',
              orElse: () => null,
            );
        if (active == null) return _current;
        _current = ActiveCalcConfig.fromMap(active);
        return _current;
      }).handleError((Object _) {});
    } catch (_) {
      return Stream<ActiveCalcConfig>.value(_current);
    }
  }
}
