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
