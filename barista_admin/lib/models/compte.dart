class Session {
  final String jeton;
  final String nom;
  final String telephone;
  const Session(
      {required this.jeton, required this.nom, required this.telephone});

  factory Session.fromJson(Map<String, dynamic> j) {
    final u = j['utilisateur'] as Map<String, dynamic>;
    return Session(
        jeton: j['jeton'] as String,
        nom: u['nom'] as String,
        telephone: u['telephone'] as String);
  }

  Map<String, dynamic> toJson() => {
        'jeton': jeton,
        'utilisateur': {'nom': nom, 'telephone': telephone}
      };
}

class Client {
  final String id;
  final String nom;
  final String telephone;
  final String email;
  final bool actif;
  final DateTime date;
  final int commandes;
  final int depense;
  const Client(
      {required this.id,
      required this.nom,
      required this.telephone,
      required this.email,
      required this.actif,
      required this.date,
      required this.commandes,
      required this.depense});

  factory Client.fromJson(Map<String, dynamic> j) => Client(
      id: j['id'] as String,
      nom: j['nom'] as String,
      telephone: j['telephone'] as String,
      email: j['email'] as String,
      actif: j['actif'] as bool,
      date: DateTime.fromMillisecondsSinceEpoch((j['date'] as int) * 1000),
      commandes: j['commandes'] as int,
      depense: j['depense'] as int);
}

class Livreur {
  final String id;
  final String nom;
  final String telephone;
  final bool actif;
  final int enCours;
  final int livrees;
  const Livreur(
      {required this.id,
      required this.nom,
      required this.telephone,
      required this.actif,
      required this.enCours,
      required this.livrees});

  factory Livreur.fromJson(Map<String, dynamic> j) => Livreur(
      id: j['id'] as String,
      nom: j['nom'] as String,
      telephone: j['telephone'] as String,
      actif: j['actif'] as bool,
      enCours: j['en_cours'] as int,
      livrees: j['livrees'] as int);
}

String initiales(String nom) {
  final mots = nom.trim().split(RegExp(r'\s+')).where((m) => m.isNotEmpty);
  return mots.take(2).map((m) => m[0].toUpperCase()).join();
}
