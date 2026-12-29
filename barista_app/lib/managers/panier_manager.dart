import 'package:flutter/foundation.dart';

import '../models/commande.dart';
import '../models/produit.dart';
import '../services/stockage.dart';
import 'catalogue_manager.dart';

class LignePanier {
  final Produit produit;
  final FormatProduit format;
  final int quantite;
  const LignePanier(this.produit, this.format, this.quantite);

  int get prixUnitaire => CatalogueManager.instance.prixDe(produit, format);
  int get total => prixUnitaire * quantite;
  int get totalSansRemise => format.prix * quantite;
  bool get disponible => produit.formatDisponible(format);
}

class PanierManager extends ChangeNotifier {
  PanierManager._();
  static final PanierManager instance = PanierManager._();

  static const int quantiteMax = 99;

  /// Quantité par identifiant de format, dans l'ordre d'ajout.
  final Map<String, int> _quantites = {};
  bool _charge = false;

  /// Les prix viennent toujours du catalogue courant.
  List<LignePanier> get lignes {
    final l = <LignePanier>[];
    for (final e in _quantites.entries) {
      final t = CatalogueManager.instance.trouverFormat(e.key);
      if (t != null) l.add(LignePanier(t.$1, t.$2, e.value));
    }
    return l;
  }

  Map<String, int> get quantites => Map.unmodifiable(_quantites);
  bool get estVide => _quantites.isEmpty;
  int get totalArticles => _quantites.values.fold(0, (s, q) => s + q);
  int get sousTotal => lignes.fold(0, (s, l) => s + l.total);
  int get economies =>
      lignes.fold(0, (s, l) => s + l.totalSansRemise - l.total);
  int get fraisLivraison =>
      CatalogueManager.instance.catalogue?.fraisLivraison ?? 0;
  int get totalPrix => sousTotal + fraisLivraison;
  bool get commandable => !estVide && lignes.every((l) => l.disponible);

  int quantiteDe(String formatId) => _quantites[formatId] ?? 0;

  void ajouter(FormatProduit f, [int quantite = 1]) =>
      definir(f.id, quantiteDe(f.id) + quantite);

  void definir(String formatId, int quantite) {
    if (quantite <= 0) {
      _quantites.remove(formatId);
    } else {
      _quantites[formatId] = quantite.clamp(1, quantiteMax);
    }
    _enregistrer();
  }

  void vider() {
    _quantites.clear();
    _enregistrer();
  }

  /// Remet les articles encore vendus d'une ancienne commande.
  /// Retourne le nombre de lignes qui n'ont pas pu être reprises.
  int recommander(Commande c) {
    var absents = 0;
    for (final l in c.lignes) {
      final t = CatalogueManager.instance.trouverFormat(l.formatId);
      if (t == null || !t.$1.formatDisponible(t.$2)) {
        absents++;
      } else {
        _quantites[l.formatId] =
            (quantiteDe(l.formatId) + l.quantite).clamp(1, quantiteMax);
      }
    }
    _enregistrer();
    return absents;
  }

  /// Relit le panier enregistré, puis retire les formats disparus du catalogue.
  Future<void> synchroniser() async {
    if (!_charge) {
      _charge = true;
      final j = await Stockage.lire('panier');
      if (j is Map<String, dynamic>) {
        for (final e in j.entries) {
          if (e.value is int && e.value as int > 0) {
            _quantites.putIfAbsent(e.key, () => e.value as int);
          }
        }
      }
    }
    _quantites.removeWhere(
        (id, _) => CatalogueManager.instance.trouverFormat(id) == null);
    notifyListeners();
  }

  void _enregistrer() {
    notifyListeners();
    Stockage.ecrire('panier', _quantites);
  }
}
