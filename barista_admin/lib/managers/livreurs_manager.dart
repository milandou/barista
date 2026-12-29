import 'package:flutter/foundation.dart';

import '../models/compte.dart';
import '../services/admin_api.dart';

class LivreursManager extends ChangeNotifier {
  LivreursManager._();
  static final LivreursManager instance = LivreursManager._();

  List<Livreur> livreurs = const [];
  bool charge = false;
  ApiException? erreur;
  int _session = 0;

  List<Livreur> get actifs => livreurs.where((l) => l.actif).toList();

  Future<void> charger() async {
    final s = _session;
    try {
      final l = await AdminApi.instance.livreurs();
      if (s != _session) return;
      livreurs = l;
      charge = true;
      erreur = null;
    } on ApiException catch (e) {
      if (s != _session) return;
      erreur = e;
    }
    notifyListeners();
  }

  Future<void> enregistrer(
      String? id, String nom, String telephone, String motDePasse) async {
    livreurs = await AdminApi.instance
        .enregistrerLivreur(id, nom, telephone, motDePasse);
    charge = true;
    notifyListeners();
  }

  Future<void> activer(String id, bool actif) async {
    await AdminApi.instance.activer(id, actif);
    await charger();
  }

  void reinitialiser() {
    _session++;
    livreurs = const [];
    charge = false;
    erreur = null;
    notifyListeners();
  }
}
