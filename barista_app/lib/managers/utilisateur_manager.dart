import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/compte.dart';
import '../services/barista_api.dart';
import '../services/stockage.dart';
import 'commandes_manager.dart';
import 'panier_manager.dart';

/// Session, profil et adresses du client.
class UtilisateurManager extends ChangeNotifier {
  UtilisateurManager._();
  static final UtilisateurManager instance = UtilisateurManager._();

  Session? _session;
  List<Adresse> adresses = const [];
  bool adressesChargees = false;
  ApiException? erreurAdresses;

  bool get connecte => _session != null;
  Utilisateur get utilisateur =>
      _session?.utilisateur ?? const Utilisateur(nom: '', telephone: '');

  /// Retrouve la session du dernier lancement. En démonstration, rien n'est
  /// conservé entre deux lancements.
  Future<void> restaurer() async {
    if (AppConfig.demo) return;
    final j = await Stockage.lire('session');
    if (j is! Map<String, dynamic>) return;
    try {
      _ouvrir(Session.fromJson(j));
    } catch (_) {
      await Stockage.ecrire('session', null);
    }
  }

  Future<void> connecter(String telephone, String motDePasse) async =>
      _entrer(await BaristaApi.instance.connexion(telephone, motDePasse));

  Future<void> inscrire(
          String nom, String telephone, String motDePasse) async =>
      _entrer(
          await BaristaApi.instance.inscription(nom, telephone, motDePasse));

  void _entrer(Session s) {
    _ouvrir(s);
    _enregistrer();
  }

  void _ouvrir(Session s) {
    _session = s;
    BaristaApi.instance.jeton = s.jeton;
    notifyListeners();
  }

  void _enregistrer() {
    if (!AppConfig.demo) Stockage.ecrire('session', _session?.toJson());
  }

  Future<void> deconnecter() async {
    final fin = BaristaApi.instance.deconnexion().catchError((_) {});
    oublier();
    PanierManager.instance.vider();
    await fin;
  }

  /// Efface la session locale (déconnexion ou jeton refusé). Après une simple
  /// expiration le panier est conservé.
  void oublier() {
    _session = null;
    BaristaApi.instance.jeton = null;
    adresses = const [];
    adressesChargees = false;
    CommandesManager.instance.reinitialiser();
    _enregistrer();
    notifyListeners();
  }

  Future<void> modifier(Utilisateur u) async {
    final r = await BaristaApi.instance.modifierProfil(u);
    _session = Session(jeton: _session!.jeton, utilisateur: r);
    _enregistrer();
    notifyListeners();
  }

  Future<void> chargerAdresses() async {
    erreurAdresses = null;
    try {
      adresses = await BaristaApi.instance.adresses();
      adressesChargees = true;
    } on ApiException catch (e) {
      erreurAdresses = e;
    }
    notifyListeners();
  }

  Future<Adresse> enregistrerAdresse(Adresse a) async {
    final r = await BaristaApi.instance.enregistrerAdresse(a);
    final existe = adresses.any((x) => x.id == r.id);
    adresses = existe
        ? [for (final x in adresses) x.id == r.id ? r : x]
        : [...adresses, r];
    notifyListeners();
    return r;
  }

  Future<void> supprimerAdresse(String id) async {
    await BaristaApi.instance.supprimerAdresse(id);
    adresses = adresses.where((a) => a.id != id).toList();
    notifyListeners();
  }
}
