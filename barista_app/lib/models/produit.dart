/// Un conditionnement vendable : « Moyen 25 cl », « Lot de 4 »…
class FormatProduit {
  final String id;
  final String nom;
  final String volume;

  /// Nombre d'unités contenues (lots).
  final int unites;

  /// Prix catalogue, hors remise.
  final int prix;
  final bool disponible;

  const FormatProduit(
      {required this.id,
      required this.nom,
      required this.volume,
      required this.unites,
      required this.prix,
      required this.disponible});

  factory FormatProduit.fromJson(Map<String, dynamic> j) => FormatProduit(
        id: j['id'] as String,
        nom: j['nom'] as String,
        volume: j['volume'] as String,
        unites: j['unites'] as int,
        prix: j['prix'] as int,
        disponible: j['disponible'] as bool,
      );

  bool get estLot => unites > 1;
}

/// Article contenu dans un pack.
class ArticlePack {
  final String formatId;
  final String nom;
  final int quantite;

  const ArticlePack(
      {required this.formatId, required this.nom, required this.quantite});

  factory ArticlePack.fromJson(Map<String, dynamic> j) => ArticlePack(
      formatId: j['format_id'] as String,
      nom: j['nom'] as String,
      quantite: j['quantite'] as int);
}

/// Tranches proposées par le filtre « Format ».
enum TailleFormat {
  petit('Jusqu\'à 10 cl'),
  moyen('25 à 33 cl'),
  grand('35 cl et plus'),
  piece('À la pièce'),
  lot('Lots et packs');

  final String libelle;
  const TailleFormat(this.libelle);
}

class Produit {
  final String id;
  final String nom;
  final String marque;
  final String categorie;
  final String description;
  final List<String> notes;

  /// Illustration dessinée par l'application, utilisée sans photo.
  final String visuel;

  /// Photo : chemin d'asset ou URL https.
  final String? image;
  final int commandes;
  final bool nouveau;

  /// Remise propre au produit, en %.
  final int remise;
  final bool _disponible;
  final List<FormatProduit> formats;
  final List<ArticlePack> contenu;

  const Produit({
    required this.id,
    required this.nom,
    required this.marque,
    required this.categorie,
    required this.description,
    required this.notes,
    required this.visuel,
    required this.image,
    required this.commandes,
    required this.nouveau,
    required this.remise,
    required bool disponible,
    required this.formats,
    required this.contenu,
  }) : _disponible = disponible;

  factory Produit.fromJson(Map<String, dynamic> j) => Produit(
        id: j['id'] as String,
        nom: j['nom'] as String,
        marque: j['marque'] as String,
        categorie: j['categorie'] as String,
        description: j['description'] as String,
        notes: [for (final n in j['notes'] as List? ?? const []) n as String],
        visuel: j['visuel'] as String? ?? '',
        image: j['image'] as String?,
        commandes: j['commandes'] as int? ?? 0,
        nouveau: j['nouveau'] as bool? ?? false,
        remise: j['remise'] as int? ?? 0,
        disponible: j['disponible'] as bool? ?? true,
        formats: [
          for (final f in j['formats'] as List)
            FormatProduit.fromJson(f as Map<String, dynamic>)
        ],
        contenu: [
          for (final a in j['contenu'] as List? ?? const [])
            ArticlePack.fromJson(a as Map<String, dynamic>)
        ],
      );

  bool get estPack => contenu.isNotEmpty;
  bool get disponible => _disponible && formats.any((f) => f.disponible);
  bool formatDisponible(FormatProduit f) => _disponible && f.disponible;

  /// Format présenté par défaut : le premier disponible.
  FormatProduit get formatParDefaut =>
      formats.firstWhere((f) => f.disponible, orElse: () => formats.first);

  TailleFormat tailleDe(FormatProduit f) {
    if (estPack || f.estLot) return TailleFormat.lot;
    final cl = RegExp(r'^(\d+) cl$').firstMatch(f.volume);
    if (cl == null) return TailleFormat.piece;
    final v = int.parse(cl.group(1)!);
    return v <= 10
        ? TailleFormat.petit
        : (v < 35 ? TailleFormat.moyen : TailleFormat.grand);
  }
}

class Categorie {
  final String id;
  final String nom;
  final String icone;
  const Categorie({required this.id, required this.nom, required this.icone});

  factory Categorie.fromJson(Map<String, dynamic> j) => Categorie(
      id: j['id'] as String,
      nom: j['nom'] as String,
      icone: j['icone'] as String);
}

class HappyHour {
  final int debut;
  final int fin;
  final int remise;
  final List<String> categories;
  const HappyHour(
      {required this.debut,
      required this.fin,
      required this.remise,
      required this.categories});

  factory HappyHour.fromJson(Map<String, dynamic> j) => HappyHour(
      debut: j['debut'] as int,
      fin: j['fin'] as int,
      remise: j['remise'] as int,
      categories: List<String>.from(j['categories'] as List));

  bool actif(DateTime d) => d.hour >= debut && d.hour < fin;
}

/// Bannière du carrousel d'accueil, écrite dans l'administration. Un texte
/// vide prend la valeur du moment : prix du produit, horaires du Happy Hour.
class Banniere {
  final String image;
  final String surTitre;
  final String titre;
  final String badge;
  final String bouton;

  /// `produit`, `categorie`, `offres`, `catalogue` ou `happy_hour`.
  final String lienType;
  final String lienId;
  const Banniere(
      {required this.image,
      required this.surTitre,
      required this.titre,
      required this.badge,
      required this.bouton,
      required this.lienType,
      required this.lienId});

  factory Banniere.fromJson(Map<String, dynamic> j) => Banniere(
      image: j['image'] as String,
      surTitre: j['sur_titre'] as String,
      titre: j['titre'] as String,
      badge: j['badge'] as String,
      bouton: j['bouton'] as String,
      lienType: j['lien_type'] as String,
      lienId: j['lien_id'] as String);
}

class MoyenPaiement {
  final String id;
  final String nom;
  final String description;
  final String icone;
  const MoyenPaiement(
      {required this.id,
      required this.nom,
      required this.description,
      required this.icone});

  factory MoyenPaiement.fromJson(Map<String, dynamic> j) => MoyenPaiement(
      id: j['id'] as String,
      nom: j['nom'] as String,
      description: j['description'] as String,
      icone: j['icone'] as String);
}

class Catalogue {
  final List<Categorie> categories;
  final List<Produit> produits;
  final HappyHour happyHour;
  final List<Banniere> bannieres;
  final int fraisLivraison;
  final List<MoyenPaiement> paiements;

  const Catalogue(
      {required this.categories,
      required this.produits,
      required this.happyHour,
      required this.bannieres,
      required this.fraisLivraison,
      required this.paiements});

  factory Catalogue.fromJson(Map<String, dynamic> j) => Catalogue(
        categories: [
          for (final c in j['categories'] as List)
            Categorie.fromJson(c as Map<String, dynamic>)
        ],
        produits: [
          for (final p in j['produits'] as List)
            Produit.fromJson(p as Map<String, dynamic>)
        ],
        happyHour: HappyHour.fromJson(j['happy_hour'] as Map<String, dynamic>),
        bannieres: [
          for (final b in j['bannieres'] as List? ?? const [])
            Banniere.fromJson(b as Map<String, dynamic>)
        ],
        fraisLivraison:
            (j['livraison'] as Map<String, dynamic>)['frais'] as int,
        paiements: [
          for (final p in j['paiements'] as List)
            MoyenPaiement.fromJson(p as Map<String, dynamic>)
        ],
      );

  /// La meilleure remise s'applique, sans cumul (même règle que le serveur).
  int remiseDe(Produit p, DateTime d) {
    final happy =
        happyHour.actif(d) && happyHour.categories.contains(p.categorie)
            ? happyHour.remise
            : 0;
    return happy > p.remise ? happy : p.remise;
  }

  int prixDe(Produit p, FormatProduit f, DateTime d) =>
      (f.prix * (100 - remiseDe(p, d)) + 50) ~/ 100;
}
