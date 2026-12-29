class Jour {
  final DateTime date;

  /// Montant des commandes remises ce jour-là (paiement à la livraison).
  final int encaisse;
  final int livrees;
  final int commandes;
  const Jour(
      {required this.date,
      required this.encaisse,
      required this.livrees,
      required this.commandes});

  factory Jour.fromJson(Map<String, dynamic> j) => Jour(
      date: DateTime.parse(j['date'] as String),
      encaisse: j['encaisse'] as int,
      livrees: j['livrees'] as int,
      commandes: j['commandes'] as int);
}

class MeilleureVente {
  final String nom;
  final String visuel;
  final String? image;
  final int quantite;
  const MeilleureVente(
      {required this.nom,
      required this.visuel,
      required this.image,
      required this.quantite});

  factory MeilleureVente.fromJson(Map<String, dynamic> j) => MeilleureVente(
      nom: j['nom'] as String,
      visuel: j['visuel'] as String,
      image: j['image'] as String?,
      quantite: j['quantite'] as int);
}

class Tableau {
  /// Sept jours, aujourd'hui en dernier.
  final List<Jour> semaine;
  final List<MeilleureVente> meilleurs;
  const Tableau({required this.semaine, required this.meilleurs});

  factory Tableau.fromJson(Map<String, dynamic> j) => Tableau(semaine: [
        for (final x in j['semaine'] as List)
          Jour.fromJson(x as Map<String, dynamic>)
      ], meilleurs: [
        for (final x in j['meilleurs'] as List)
          MeilleureVente.fromJson(x as Map<String, dynamic>)
      ]);

  Jour get aujourdhui => semaine.last;
  int get totalSemaine => semaine.fold(0, (s, j) => s + j.encaisse);
}
