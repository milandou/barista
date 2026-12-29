/// Ce que la bannière ouvre dans l'application cliente.
enum LienBanniere {
  produit('produit', 'Un produit'),
  categorie('categorie', 'Une catégorie'),
  offres('offres', 'Les offres'),
  catalogue('catalogue', 'Tout le catalogue'),
  happyHour('happy_hour', 'Happy Hour');

  final String code;
  final String libelle;
  const LienBanniere(this.code, this.libelle);

  static LienBanniere depuis(String code) =>
      values.firstWhere((l) => l.code == code, orElse: () => catalogue);
}

/// Bannière du carrousel d'accueil. `id` vide : pas encore enregistrée.
class Banniere {
  final String id;
  final String? image;
  final String surTitre;
  final String titre;
  final String badge;
  final String bouton;
  final LienBanniere lien;

  /// Produit ou catégorie visé, vide pour les autres liens.
  final String lienId;
  final bool active;

  const Banniere(
      {this.id = '',
      this.image,
      required this.surTitre,
      required this.titre,
      required this.badge,
      required this.bouton,
      required this.lien,
      required this.lienId,
      required this.active});

  factory Banniere.fromJson(Map<String, dynamic> j) => Banniere(
      id: j['id'] as String,
      image: j['image'] as String?,
      surTitre: j['sur_titre'] as String,
      titre: j['titre'] as String,
      badge: j['badge'] as String,
      bouton: j['bouton'] as String,
      lien: LienBanniere.depuis(j['lien_type'] as String),
      lienId: j['lien_id'] as String,
      active: j['actif'] as bool);

  /// L'image a sa propre route : elle n'est pas envoyée ici.
  Map<String, dynamic> toJson() => {
        'sur_titre': surTitre,
        'titre': titre,
        'badge': badge,
        'bouton': bouton,
        'lien_type': lien.code,
        'lien_id': lienId,
        'actif': active,
      };
}
