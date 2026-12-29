import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/commande.dart';
import '../services/barista_api.dart';
import '../services/stockage.dart';

/// Une étape franchie par une commande.
class AlerteCommande {
  final Commande commande;
  final StatutCommande statut;
  final DateTime date;
  const AlerteCommande(this.commande, this.statut, this.date);
}

class CommandesManager extends ChangeNotifier {
  CommandesManager._();
  static final CommandesManager instance = CommandesManager._();

  static const intervalle = Duration(seconds: 10);

  List<Commande> _commandes = const [];
  bool charge = false;
  ApiException? erreur;
  DateTime? _luesJusqua;
  Timer? _minuteur;
  bool _enCours = false;
  int _version = 0;
  bool _auPremierPlan = true;

  /// Dernier changement de statut constaté pendant l'utilisation.
  final ValueNotifier<AlerteCommande?> derniereAlerte = ValueNotifier(null);

  List<Commande> get commandes => _commandes;
  List<Commande> get actives =>
      _commandes.where((c) => c.statut.active).toList();
  List<Commande> get terminees =>
      _commandes.where((c) => !c.statut.active).toList();

  Commande? trouver(String reference) =>
      _commandes.where((c) => c.reference == reference).firstOrNull;

  /// Notifications : l'historique des étapes, de la plus récente à la plus ancienne.
  List<AlerteCommande> get alertes => [
        for (final c in _commandes)
          for (final e in c.evenements.entries)
            AlerteCommande(c, e.key, e.value),
      ]..sort((a, b) => b.date.compareTo(a.date));

  bool estNonLue(AlerteCommande a) =>
      _luesJusqua == null || a.date.isAfter(_luesJusqua!);
  int get nonLues => alertes.where(estNonLue).length;

  Future<void> charger() async {
    if (_enCours) return;
    _enCours = true;
    if (_luesJusqua == null) {
      final j = await Stockage.lire('alertes_lues');
      if (j is int) _luesJusqua = DateTime.fromMillisecondsSinceEpoch(j);
    }
    final jeton = BaristaApi.instance.jeton;
    final version = _version;
    try {
      final recues = await BaristaApi.instance.commandes();
      // Réponse périmée si une commande a été passée ou la session changée entre-temps.
      if (jeton == BaristaApi.instance.jeton && version == _version) {
        final avant = {for (final c in _commandes) c.reference: c.statut};
        _commandes = recues;
        charge = true;
        erreur = null;
        for (final c in recues) {
          if (avant.containsKey(c.reference) &&
              avant[c.reference] != c.statut) {
            derniereAlerte.value =
                AlerteCommande(c, c.statut, c.evenements[c.statut] ?? c.date);
          }
        }
      }
    } on ApiException catch (e) {
      // Une actualisation ratée ne masque pas les commandes déjà affichées.
      if (jeton == BaristaApi.instance.jeton) erreur = e;
    }
    _enCours = false;
    _planifier();
    notifyListeners();
  }

  Future<Commande> commander(BrouillonCommande b) async {
    final c = await BaristaApi.instance.commander(b);
    _version++;
    _commandes = [c, ..._commandes.where((x) => x.reference != c.reference)];
    charge = true;
    _planifier();
    notifyListeners();
    return c;
  }

  void marquerLues() {
    final l = alertes;
    if (l.isEmpty || !estNonLue(l.first)) return;
    _luesJusqua = l.first.date;
    Stockage.ecrire('alertes_lues', _luesJusqua!.millisecondsSinceEpoch);
    notifyListeners();
  }

  /// Le suivi automatique s'arrête en arrière-plan et sans commande active.
  void premierPlan(bool actif) {
    if (_auPremierPlan == actif) return;
    _auPremierPlan = actif;
    if (actif && BaristaApi.instance.jeton != null) {
      charger();
    } else {
      _planifier();
    }
  }

  void _planifier() {
    _minuteur?.cancel();
    _minuteur = null;
    if (_auPremierPlan &&
        BaristaApi.instance.jeton != null &&
        actives.isNotEmpty) _minuteur = Timer(intervalle, charger);
  }

  void reinitialiser() {
    _minuteur?.cancel();
    _minuteur = null;
    _commandes = const [];
    charge = false;
    erreur = null;
    _luesJusqua = null;
    Stockage.ecrire('alertes_lues', null);
    derniereAlerte.value = null;
    notifyListeners();
  }
}
