import 'package:flutter/foundation.dart';

import '../models/session.dart';
import '../services/livreur_api.dart';
import '../services/stockage.dart';
import 'livraisons_manager.dart';

/// Session du livreur.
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
    _ouvrir(await LivreurApi.instance.connexion(telephone, motDePasse));
    await Stockage.ecrire('session', _session!.toJson());
  }

  void _ouvrir(Session s) {
    _session = s;
    LivreurApi.instance.jeton = s.jeton;
    notifyListeners();
  }

  Future<void> deconnecter() async {
    final fin = LivreurApi.instance.deconnexion().catchError((_) {});
    oublier();
    await fin;
  }

  /// Efface tout ce qui vient du serveur (déconnexion ou jeton refusé).
  void oublier() {
    _session = null;
    LivreurApi.instance.jeton = null;
    Stockage.ecrire('session', null);
    LivraisonsManager.instance.reinitialiser();
    notifyListeners();
  }
}
