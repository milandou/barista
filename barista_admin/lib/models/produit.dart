/// Un conditionnement vendable. `id` vide : pas encore enregistré.
class FormatProduit {
  final String id;
  final String nom;
  final String volume;
  final int unites;

  /// Prix hors remise.
  final int prix;
  final bool disponible;

  const FormatProduit(
      {this.id = '',
      required this.nom,
      required this.volume,
      this.unites = 1,
      required this.prix,
      this.disponible = true});

  factory FormatProduit.fromJson(Map<String, dynamic> j) => FormatProduit(
        id: j['id'] as String,
        nom: j['nom'] as String,
        volume: j['volume'] as String,
        unites: j['unites'] as int,
        prix: j['prix'] as int,
        disponible: j['disponible'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nom': nom,
        'volume': volume,
        'unites': unites,
        'prix': prix,
        'disponible': disponible,
      };
}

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

  Map<String, dynamic> toJson() =>
      {'format_id': formatId, 'quantite': quantite};
}

class Produit {
  final String id;
  final String nom;
  final String marque;
  final String categorie;
  final String description;
  final List<String> notes;
  final String visuel;
  final String? image;
  final int ventes;
  final bool nouveau;
  final int remise;
  final bool disponible;
  final List<FormatProduit> formats;
  final List<ArticlePack> contenu;

  const Produit({
    this.id = '',
    required this.nom,
    required this.marque,
    required this.categorie,
    this.description = '',
    this.notes = const [],
    this.visuel = '',
    this.image,
    this.ventes = 0,
    this.nouveau = false,
    this.remise = 0,
    this.disponible = true,
    required this.formats,
    this.contenu = const [],
  });

  factory Produit.fromJson(Map<String, dynamic> j) => Produit(
        id: j['id'] as String,
        nom: j['nom'] as String,
        marque: j['marque'] as String,
        categorie: j['categorie'] as String,
        description: j['description'] as String,
        notes: List<String>.from(j['notes'] as List),
        visuel: j['visuel'] as String,
        image: j['image'] as String?,
        ventes: j['commandes'] as int,
        nouveau: j['nouveau'] as bool,
        remise: j['remise'] as int,
        disponible: j['disponible'] as bool,
        formats: [
          for (final f in j['formats'] as List)
            FormatProduit.fromJson(f as Map<String, dynamic>)
        ],
        contenu: [
          for (final a in j['contenu'] as List? ?? const [])
            ArticlePack.fromJson(a as Map<String, dynamic>)
        ],
      );

  /// La photo a sa propre route : elle n'est pas envoyée ici.
  Map<String, dynamic> toJson() => {
        'nom': nom,
        'marque': marque,
        'categorie': categorie,
        'description': description,
        'notes': notes,
        'visuel': visuel,
        'nouveau': nouveau,
        'remise': remise,
        'disponible': disponible,
        'formats': [for (final f in formats) f.toJson()],
        'contenu': [for (final a in contenu) a.toJson()],
      };

  bool get estPack => contenu.isNotEmpty;

  /// Prix montré au client : premier format disponible, remise déduite
  /// (hors Happy Hour).
  int get prixAffiche {
    final f =
        formats.firstWhere((f) => f.disponible, orElse: () => formats.first);
    return (f.prix * (100 - remise) + 50) ~/ 100;
  }

  int get prixMin => formats.map((f) => f.prix).reduce((a, b) => a < b ? a : b);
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

class Reglages {
  final bool happyActif;
  final int debut;
  final int fin;
  final int remise;
  final List<String> categories;
  final int fraisLivraison;
  const Reglages(
      {required this.happyActif,
      required this.debut,
      required this.fin,
      required this.remise,
      required this.categories,
      required this.fraisLivraison});

  factory Reglages.fromJson(Map<String, dynamic> j) {
    final h = j['happy_hour'] as Map<String, dynamic>;
    return Reglages(
        happyActif: h['actif'] as bool,
        debut: h['debut'] as int,
        fin: h['fin'] as int,
        remise: h['remise'] as int,
        categories: List<String>.from(h['categories'] as List),
        fraisLivraison: j['frais_livraison'] as int);
  }

  Map<String, dynamic> toJson() => {
        'happy_hour': {
          'actif': happyActif,
          'debut': debut,
          'fin': fin,
          'remise': remise,
          'categories': categories,
        },
        'frais_livraison': fraisLivraison,
      };
}
