import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/commande.dart';
import '../services/admin_api.dart';

/// Commandes à traiter, actualisées en continu tant que l'application est
/// ouverte. L'historique, lui, se charge page par page à l'écran.
class CommandesManager extends ChangeNotifier {
  CommandesManager._();
  static final CommandesManager instance = CommandesManager._();

  static const intervalle = Duration(seconds: 10);

  List<Commande> _actives = const [];
  bool charge = false;
  ApiException? erreur;
  Timer? _minuteur;
  bool _enCours = false;
  bool _auPremierPlan = true;

  /// Change à chaque modification : une réponse partie avant est périmée.
  int _version = 0;

  /// Dernière commande arrivée pendant l'utilisation.
  final ValueNotifier<Commande?> arrivee = ValueNotifier(null);

  /// La plus ancienne d'abord : c'est la première à servir.
  List<Commande> get actives => _actives;
  int nombre(StatutCommande s) => _actives.where((c) => c.statut == s).length;

  Future<void> charger() async {
    if (_enCours) return;
    _enCours = true;
    final api = AdminApi.instance;
    final jeton = api.jeton;
    final version = _version;
    Commande? nouvelle;
    try {
      final recues = (await api.commandes(statut: 'actives')).elements;
      if (jeton == api.jeton && version == _version) {
        if (charge) {
          final connues = {for (final c in _actives) c.reference};
          nouvelle = recues
              .where((c) =>
                  c.statut == StatutCommande.confirmee &&
                  !connues.contains(c.reference))
              .lastOrNull;
        }
        _actives = recues;
        charge = true;
        erreur = null;
      }
    } on ApiException catch (e) {
      if (jeton == api.jeton) erreur = e;
    }
    _enCours = false;
    _planifier();
    notifyListeners();
    if (nouvelle != null) arrivee.value = nouvelle;
  }

  Future<Commande> changerStatut(Commande c, StatutCommande s,
          {String? livreurId}) =>
      _modifier(
          c.reference,
          AdminApi.instance
              .changerStatut(c.reference, s, livreurId: livreurId));

  Future<Commande> attribuer(Commande c, String livreurId) => _modifier(
      c.reference, AdminApi.instance.attribuer(c.reference, livreurId));

  Future<Commande> _modifier(String reference, Future<Commande> envoi) async {
    try {
      final r = await envoi;
      _version++;
      _actives = [
        for (final x in _actives)
          if (x.reference != reference) x else if (r.statut.active) r
      ];
      notifyListeners();
      return r;
    } on ApiException {
      // La commande a pu changer entre-temps : on se remet à jour.
      charger();
      rethrow;
    }
  }

  void premierPlan(bool actif) {
    if (_auPremierPlan == actif) return;
    _auPremierPlan = actif;
    if (actif && AdminApi.instance.jeton != null) {
      charger();
    } else {
      _planifier();
    }
  }

  void _planifier() {
    _minuteur?.cancel();
    _minuteur = _auPremierPlan && AdminApi.instance.jeton != null
        ? Timer(intervalle, charger)
        : null;
  }

  void reinitialiser() {
    _minuteur?.cancel();
    _minuteur = null;
    _version++;
    _actives = const [];
    charge = false;
    erreur = null;
    arrivee.value = null;
    notifyListeners();
  }
}
