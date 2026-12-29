import 'package:flutter/foundation.dart';

import '../models/compte.dart';
import '../services/admin_api.dart';
import '../services/stockage.dart';
import 'catalogue_manager.dart';
import 'commandes_manager.dart';
import 'livreurs_manager.dart';

/// Session de l'administrateur.
class SessionManager extends ChangeNotifier {
  SessionManager._();
  static final SessionManager instance = SessionManager._();

  Session? _session;
  bool get connecte => _session != null;
  String get nom => _session?.nom ?? '';
  String get telephone => _session?.telephone ?? '';

  Future<void> restaurer() async {
    final j = await Stockage.lire('session');
    if (j is! Map<String, dynamic>) return;
    try {
      _ouvrir(Session.fromJson(j));
    } catch (_) {
      await Stockage.ecrire('session', null);
    }
  }

  Future<void> connecter(String telephone, String motDePasse) async {
    _ouvrir(await AdminApi.instance.connexion(telephone, motDePasse));
    await Stockage.ecrire('session', _session!.toJson());
  }

  void _ouvrir(Session s) {
    _session = s;
    AdminApi.instance.jeton = s.jeton;
    notifyListeners();
  }

  Future<void> deconnecter() async {
    final fin = AdminApi.instance.deconnexion().catchError((_) {});
    oublier();
    await fin;
  }

  /// Efface tout ce qui vient du serveur (déconnexion ou jeton refusé).
  void oublier() {
    _session = null;
    AdminApi.instance.jeton = null;
    Stockage.ecrire('session', null);
    CommandesManager.instance.reinitialiser();
    CatalogueManager.instance.reinitialiser();
    LivreursManager.instance.reinitialiser();
    notifyListeners();
  }
}
