class Utilisateur {
  final String nom;
  final String telephone;
  final String email;
  const Utilisateur(
      {required this.nom, required this.telephone, this.email = ''});

  factory Utilisateur.fromJson(Map<String, dynamic> j) => Utilisateur(
      nom: j['nom'] as String,
      telephone: j['telephone'] as String,
      email: j['email'] as String? ?? '');

  Map<String, dynamic> toJson() =>
      {'nom': nom, 'telephone': telephone, 'email': email};

  String get prenom => nom.trim().split(RegExp(r'\s+')).first;

  String get initiales {
    final mots =
        nom.trim().split(RegExp(r'\s+')).where((m) => m.isNotEmpty).take(2);
    return mots.map((m) => m[0].toUpperCase()).join();
  }
}

class Session {
  final String jeton;
  final Utilisateur utilisateur;
  const Session({required this.jeton, required this.utilisateur});

  factory Session.fromJson(Map<String, dynamic> j) => Session(
      jeton: j['jeton'] as String,
      utilisateur:
          Utilisateur.fromJson(j['utilisateur'] as Map<String, dynamic>));

  Map<String, dynamic> toJson() =>
      {'jeton': jeton, 'utilisateur': utilisateur.toJson()};
}

enum TypeAdresse {
  domicile('Domicile'),
  bureau('Bureau'),
  autre('Autre');

  final String libelle;
  const TypeAdresse(this.libelle);
}

class Adresse {
  /// Vide tant que l'adresse n'est pas enregistrée.
  final String id;
  final TypeAdresse type;
  final String libelle;
  final String quartier;

  /// Rue, repères, étage… tout ce qui aide le livreur.
  final String detail;
  final String telephone;

  const Adresse(
      {this.id = '',
      required this.type,
      required this.libelle,
      required this.quartier,
      required this.detail,
      required this.telephone});

  factory Adresse.fromJson(Map<String, dynamic> j) => Adresse(
        id: j['id'] as String? ?? '',
        type: TypeAdresse.values.firstWhere((t) => t.name == j['type'],
            orElse: () => TypeAdresse.autre),
        libelle: j['libelle'] as String,
        quartier: j['quartier'] as String,
        detail: j['detail'] as String,
        telephone: j['telephone'] as String,
      );

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'libelle': libelle,
        'quartier': quartier,
        'detail': detail,
        'telephone': telephone
      };
}
