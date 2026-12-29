import 'package:flutter/foundation.dart';

import '../models/produit.dart';
import '../services/admin_api.dart';

class CatalogueManager extends ChangeNotifier {
  CatalogueManager._();
  static final CatalogueManager instance = CatalogueManager._();

  List<Categorie> categories = const [];
  List<Produit> produits = const [];
  bool charge = false;
  ApiException? erreur;
  int _session = 0;

  Future<void> charger() async {
    final s = _session;
    try {
      final (c, p) = await AdminApi.instance.catalogue();
      if (s != _session) return;
      categories = c;
      produits = p;
      charge = true;
      erreur = null;
    } on ApiException catch (e) {
      if (s != _session) return;
      erreur = e;
    }
    notifyListeners();
  }

  String nomCategorie(String id) =>
      categories.where((c) => c.id == id).firstOrNull?.nom ?? '';

  Produit? trouver(String id) => produits.where((p) => p.id == id).firstOrNull;

  Produit _recevoir(Produit r) {
    produits = produits.any((p) => p.id == r.id)
        ? [for (final p in produits) p.id == r.id ? r : p]
        : [...produits, r];
    notifyListeners();
    return r;
  }

  /// Enregistre le produit, puis sa photo si elle a changé.
  Future<Produit> enregistrer(Produit p) async =>
      _recevoir(await AdminApi.instance.enregistrerProduit(p));
  Future<Produit> envoyerPhoto(String id, Uint8List octets) async =>
      _recevoir(await AdminApi.instance.envoyerPhoto(id, octets));
  Future<Produit> supprimerPhoto(String id) async =>
      _recevoir(await AdminApi.instance.supprimerPhoto(id));
  Future<Produit> disponibilite(String id, bool d) async =>
      _recevoir(await AdminApi.instance.disponibilite(id, d));

  Future<void> supprimer(String id) async {
    await AdminApi.instance.supprimerProduit(id);
    produits = produits.where((p) => p.id != id).toList();
    notifyListeners();
  }

  Future<void> enregistrerCategorie(
      String? id, String nom, String icone) async {
    categories = await AdminApi.instance.enregistrerCategorie(id, nom, icone);
    notifyListeners();
  }

  Future<void> supprimerCategorie(String id) async {
    categories = await AdminApi.instance.supprimerCategorie(id);
    notifyListeners();
  }

  void reinitialiser() {
    _session++;
    categories = const [];
    produits = const [];
    charge = false;
    erreur = null;
    notifyListeners();
  }
}
