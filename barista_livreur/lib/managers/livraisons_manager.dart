import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/commande.dart';
import '../services/livreur_api.dart';

/// Livraisons confiées au livreur, actualisées en continu tant que
/// l'application est ouverte.
class LivraisonsManager extends ChangeNotifier {
  LivraisonsManager._();
  static final LivraisonsManager instance = LivraisonsManager._();

  static const intervalle = Duration(seconds: 10);

  List<Commande> _enCours = const [];
  bool charge = false;
  ApiException? erreur;
  Bilan? bilan;
  Timer? _minuteur;
  bool _chargement = false;
  bool _auPremierPlan = true;

  /// Change à chaque action du livreur : une réponse partie avant est périmée.
  int _version = 0;

  /// Remise en cours d'envoi : sa disparition de la liste est normale.
  String? _enValidation;

  /// Augmente à chaque remise : l'historique se recharge.
  int remises = 0;

  /// Livraison confiée pendant l'utilisation.
  final ValueNotifier<Commande?> arrivee = ValueNotifier(null);

  /// Livraison annulée ou confiée à un autre pendant l'utilisation.
  final ValueNotifier<Commande?> retiree = ValueNotifier(null);

  /// En route d'abord, puis les plus anciennes.
  List<Commande> get enCours => _enCours;
  List<Commande> avec(StatutCommande s) => [
        for (final c in _enCours)
          if (c.statut == s) c
      ];

  Commande? trouver(String reference) =>
      _enCours.where((c) => c.reference == reference).firstOrNull;

  Future<void> charger() async {
    if (_chargement) return;
    _chargement = true;
    final api = LivreurApi.instance;
    final jeton = api.jeton;
    final version = _version;
    Commande? nouvelle, perdue;
    try {
      final recues = await api.enCours();
      if (jeton == api.jeton && version == _version) {
        if (charge) {
          nouvelle = _absente(recues, _enCours);
          perdue = _absente(_enCours, recues);
          if (perdue?.reference == _enValidation) perdue = null;
        }
        _enCours = recues;
        charge = true;
        erreur = null;
      }
    } on ApiException catch (e) {
      if (jeton == api.jeton) erreur = e;
    }
    _chargement = false;
    _planifier();
    notifyListeners();
    if (perdue != null) retiree.value = perdue;
    if (nouvelle != null) arrivee.value = nouvelle;
  }

  /// Dernière commande de [a] qui n'est pas dans [b].
  static Commande? _absente(List<Commande> a, List<Commande> b) {
    final connues = {for (final c in b) c.reference};
    return a.where((c) => !connues.contains(c.reference)).lastOrNull;
  }

  Future<void> chargerBilan() async {
    final api = LivreurApi.instance;
    final jeton = api.jeton;
    try {
      final b = await api.bilan();
      if (jeton != api.jeton) return;
      bilan = b;
      notifyListeners();
    } on ApiException {
      // Le dernier bilan connu reste affiché.
    }
  }

  Future<Commande> partir(Commande c) async {
    final r = await LivreurApi.instance.partir(c.reference);
    _version++;
    _enCours = [for (final x in _enCours) x.reference == r.reference ? r : x];
    notifyListeners();
    return r;
  }

  /// Confirme la remise. Une réponse perdue en route ne doit pas laisser croire
  /// à un échec : on vérifie alors l'état réel de la commande.
  Future<void> valider(Commande c, String pin) async {
    final api = LivreurApi.instance;
    _enValidation = c.reference;
    try {
      await api.valider(c.reference, pin);
    } on ApiException catch (e) {
      final livree = e.code == 'pin_deja_utilise' ||
          e.horsLigne &&
              await api
                  .livraison(c.reference)
                  .then((x) => x.statut == StatutCommande.livree)
                  .catchError((_) => false);
      if (!livree) rethrow;
    } finally {
      _enValidation = null;
    }
    _version++;
    remises++;
    _enCours = [
      for (final x in _enCours)
        if (x.reference != c.reference) x
    ];
    notifyListeners();
    chargerBilan();
  }

  void premierPlan(bool actif) {
    if (_auPremierPlan == actif) return;
    _auPremierPlan = actif;
    if (actif && LivreurApi.instance.jeton != null) {
      charger();
    } else {
      _planifier();
    }
  }

  void _planifier() {
    _minuteur?.cancel();
    _minuteur = _auPremierPlan && LivreurApi.instance.jeton != null
        ? Timer(intervalle, charger)
        : null;
  }

  void reinitialiser() {
    _minuteur?.cancel();
    _minuteur = null;
    _version++;
    _enCours = const [];
    charge = false;
    erreur = null;
    bilan = null;
    arrivee.value = null;
    retiree.value = null;
    notifyListeners();
  }
}
