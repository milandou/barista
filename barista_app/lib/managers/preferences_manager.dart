import 'package:flutter/foundation.dart';

import '../services/stockage.dart';

/// Préférences et favoris, propres à l'appareil.
class PreferencesManager extends ChangeNotifier {
  PreferencesManager._();
  static final PreferencesManager instance = PreferencesManager._();

  final Set<String> _favoris = {};
  bool alertesSuivi = true;
  bool animationsReduites = false;
  String? paiementPrefere;
  String? adressePreferee;
  List<String> recherches = [];

  Set<String> get favoris => Set.unmodifiable(_favoris);
  bool estFavori(String id) => _favoris.contains(id);

  Future<void> charger() async {
    final j = await Stockage.lire('preferences');
    if (j is! Map<String, dynamic>) return;
    _favoris.addAll([for (final f in j['favoris'] as List? ?? const []) '$f']);
    recherches = [for (final r in j['recherches'] as List? ?? const []) '$r'];
    alertesSuivi = j['alertes_suivi'] != false;
    animationsReduites = j['animations_reduites'] == true;
    paiementPrefere = j['paiement'] as String?;
    adressePreferee = j['adresse'] as String?;
    notifyListeners();
  }

  void basculerFavori(String id) =>
      modifier(() => _favoris.remove(id) || _favoris.add(id));

  void noterRecherche(String texte) {
    final t = texte.trim();
    if (t.length < 2) return;
    modifier(() => recherches = [
          t,
          ...recherches.where((r) => r.toLowerCase() != t.toLowerCase())
        ].take(6).toList());
  }

  void modifier(void Function() changement) {
    changement();
    notifyListeners();
    Stockage.ecrire('preferences', {
      'favoris': _favoris.toList(),
      'recherches': recherches,
      'alertes_suivi': alertesSuivi,
      'animations_reduites': animationsReduites,
      'paiement': paiementPrefere,
      'adresse': adressePreferee,
    });
  }
}
