import 'package:flutter/foundation.dart';

import '../models/produit.dart';
import '../services/barista_api.dart';
import 'panier_manager.dart';

class CatalogueManager extends ChangeNotifier {
  CatalogueManager._();
  static final CatalogueManager instance = CatalogueManager._();

  /// Remplaçable dans les tests.
  DateTime Function() horloge = DateTime.now;

  Catalogue? catalogue;
  ApiException? erreur;
  bool chargement = false;

  List<Produit> get produits => catalogue?.produits ?? const [];
  List<Categorie> get categories => catalogue?.categories ?? const [];

  Future<void> charger() async {
    if (chargement) return;
    chargement = true;
    erreur = null;
    notifyListeners();
    try {
      catalogue = await BaristaApi.instance.catalogue();
      await PanierManager.instance.synchroniser();
    } on ApiException catch (e) {
      erreur = e;
    }
    chargement = false;
    notifyListeners();
  }

  bool get happyHourActif => catalogue?.happyHour.actif(horloge()) ?? false;
  int remiseDe(Produit p) => catalogue?.remiseDe(p, horloge()) ?? 0;
  int prixDe(Produit p, FormatProduit f) =>
      catalogue?.prixDe(p, f, horloge()) ?? f.prix;

  /// Prix du moment d'un article de pack, ou `null` s'il n'est plus vendu seul.
  int? prixArticle(ArticlePack a) {
    final t = trouverFormat(a.formatId);
    return t == null ? null : prixDe(t.$1, t.$2) * a.quantite;
  }

  /// Ce que coûteraient les mêmes articles achetés séparément, maintenant.
  int? valeurSeparee(Produit p, FormatProduit f) {
    if (p.estPack) {
      var total = 0;
      for (final a in p.contenu) {
        final x = prixArticle(a);
        if (x == null) return null;
        total += x;
      }
      return total;
    }
    if (!f.estLot) return null;
    final unite = p.formats.where((u) => u.unites == 1).firstOrNull;
    return unite == null ? null : prixDe(p, unite) * f.unites;
  }

  /// Économie réelle d'un pack ou d'un lot au prix du moment (0 si aucune).
  int economie(Produit p, FormatProduit f) {
    final gain = (valeurSeparee(p, f) ?? 0) - prixDe(p, f);
    return gain > 0 ? gain : 0;
  }

  (Produit, FormatProduit)? trouverFormat(String formatId) {
    for (final p in produits) {
      for (final f in p.formats) {
        if (f.id == formatId) return (p, f);
      }
    }
    return null;
  }

  Produit? trouver(String id) {
    for (final p in produits) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nomCategorie(String id) =>
      categories.where((c) => c.id == id).map((c) => c.nom).firstOrNull ?? id;

  List<Produit> get meilleuresVentes =>
      produits.where((p) => p.commandes > 0).toList()
        ..sort((a, b) => b.commandes.compareTo(a.commandes));
  List<Produit> get nouveautes => produits.where((p) => p.nouveau).toList();
  List<Produit> get offres => produits.where((p) => remiseDe(p) > 0).toList();

  /// Packs, puis produits proposés en lot.
  List<Produit> get packs => [
        ...produits.where((p) => p.estPack),
        ...produits.where((p) =>
            !p.estPack &&
            p.formats.any((f) => f.estLot && p.formatDisponible(f))),
      ];

  bool estMeilleureVente(Produit p) => meilleuresVentes.take(3).contains(p);

  List<Produit> similaires(Produit p, {int max = 6}) {
    final autres = produits.where((x) => x.id != p.id && x.disponible).toList();
    int score(Produit x) =>
        (x.categorie == p.categorie ? 4 : 0) +
        (x.marque == p.marque ? 1 : 0) +
        2 * x.notes.where(p.notes.contains).length;
    autres.sort((a, b) => score(b).compareTo(score(a)));
    return autres.take(max).toList();
  }

  /// Produits jamais mis en avant ailleurs, en commençant par les catégories
  /// que le client consulte ou achète déjà.
  List<Produit> recommandations(
      Set<String> categoriesAimees, Set<String> dejaVus) {
    final l =
        produits.where((p) => p.disponible && !dejaVus.contains(p.id)).toList();
    l.sort((a, b) =>
        (categoriesAimees.contains(b.categorie) ? 1 : 0) -
        (categoriesAimees.contains(a.categorie) ? 1 : 0));
    return l;
  }

  static String normaliser(String s) {
    const de = 'àâäéèêëîïôöùûüçœ', vers = 'aaaeeeeiioouuuco';
    final b = StringBuffer();
    for (final c in s.toLowerCase().trim().split('')) {
      final i = de.indexOf(c);
      b.write(i < 0 ? c : vers[i]);
    }
    return b.toString();
  }

  /// Recherche tolérante aux accents : nom d'abord, puis le reste de la fiche.
  List<Produit> rechercher(String texte) {
    final mots = normaliser(texte)
        .split(RegExp(r'\s+'))
        .where((m) => m.isNotEmpty)
        .toList();
    if (mots.isEmpty) return const [];
    final notes = <Produit, int>{};
    for (final p in produits) {
      final nom = normaliser(p.nom);
      final fiche = normaliser([
        p.nom,
        p.marque,
        nomCategorie(p.categorie),
        p.description,
        ...p.notes,
        for (final f in p.formats) '${f.nom} ${f.volume}',
      ].join(' '));
      if (!mots.every(fiche.contains)) continue;
      notes[p] =
          nom.startsWith(mots.first) ? 3 : (nom.contains(mots.first) ? 2 : 1);
    }
    return notes.keys.toList()..sort((a, b) => notes[b]!.compareTo(notes[a]!));
  }
}
