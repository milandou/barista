enum StatutCommande {
  confirmee('confirmee', 'Nouvelle', 'Reçue'),
  enPreparation('en_preparation', 'En préparation', 'Préparation'),
  enLivraison('en_livraison', 'En livraison', 'Livraison'),
  livree('livree', 'Livrée', 'Livrée'),
  annulee('annulee', 'Annulée', 'Annulée');

  final String code;
  final String libelle;

  /// Nom court de l'étape, sous la barre de progression.
  final String etape;
  const StatutCommande(this.code, this.libelle, this.etape);

  static StatutCommande depuis(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => confirmee);

  static const etapes = [confirmee, enPreparation, enLivraison, livree];
  bool get active => this != livree && this != annulee;
}

/// Ligne figée au moment de l'achat : elle ne suit pas les évolutions du catalogue.
class LigneCommande {
  final String nom;
  final String format;
  final String volume;
  final String visuel;
  final String? image;
  final int prixUnitaire;
  final int quantite;

  const LigneCommande({
    required this.nom,
    required this.format,
    required this.volume,
    required this.visuel,
    required this.image,
    required this.prixUnitaire,
    required this.quantite,
  });

  factory LigneCommande.fromJson(Map<String, dynamic> j) => LigneCommande(
        nom: j['nom'] as String,
        format: j['format'] as String,
        volume: j['volume'] as String,
        visuel: j['visuel'] as String,
        image: j['image'] as String?,
        prixUnitaire: j['prix_unitaire'] as int,
        quantite: j['quantite'] as int,
      );

  int get sousTotal => prixUnitaire * quantite;
}

/// Nom et numéro d'un client ou d'un livreur.
class Contact {
  final String nom;
  final String telephone;
  const Contact({required this.nom, required this.telephone});

  factory Contact.fromJson(Map<String, dynamic> j) =>
      Contact(nom: j['nom'] as String, telephone: j['telephone'] as String);
}

class Adresse {
  final String libelle;
  final String quartier;
  final String detail;
  final String telephone;
  const Adresse(
      {required this.libelle,
      required this.quartier,
      required this.detail,
      required this.telephone});

  factory Adresse.fromJson(Map<String, dynamic> j) => Adresse(
        libelle: j['libelle'] as String,
        quartier: j['quartier'] as String,
        detail: j['detail'] as String,
        telephone: j['telephone'] as String,
      );
}

/// Commande vue par l'administration. Le code PIN n'est jamais transmis ici :
/// seul le client le connaît.
class Commande {
  final String reference;
  final DateTime date;
  final StatutCommande statut;
  final List<LigneCommande> lignes;
  final int sousTotal;
  final int fraisLivraison;
  final int total;
  final String paiement;
  final Adresse adresse;
  final String note;
  final Contact client;
  final Contact? livreur;
  final String? livreurId;

  /// Trop de codes erronés : la remise est bloquée quelques minutes.
  final bool pinBloque;
  final Map<StatutCommande, DateTime> evenements;

  const Commande({
    required this.reference,
    required this.date,
    required this.statut,
    required this.lignes,
    required this.sousTotal,
    required this.fraisLivraison,
    required this.total,
    required this.paiement,
    required this.adresse,
    required this.note,
    required this.client,
    required this.livreur,
    required this.livreurId,
    required this.pinBloque,
    required this.evenements,
  });

  static DateTime _date(Object? s) =>
      DateTime.fromMillisecondsSinceEpoch((s! as int) * 1000);

  factory Commande.fromJson(Map<String, dynamic> j) => Commande(
        reference: j['reference'] as String,
        date: _date(j['date']),
        statut: StatutCommande.depuis(j['statut'] as String),
        lignes: [
          for (final l in j['lignes'] as List)
            LigneCommande.fromJson(l as Map<String, dynamic>)
        ],
        sousTotal: j['sous_total'] as int,
        fraisLivraison: j['frais_livraison'] as int,
        total: j['total'] as int,
        paiement: j['paiement'] as String,
        adresse: Adresse.fromJson(j['adresse'] as Map<String, dynamic>),
        note: j['note'] as String? ?? '',
        client: Contact.fromJson(j['client'] as Map<String, dynamic>),
        livreur: j['livreur'] == null
            ? null
            : Contact.fromJson(j['livreur'] as Map<String, dynamic>),
        livreurId: j['livreur_id'] as String?,
        pinBloque: j['pin_bloque'] as bool? ?? false,
        evenements: {
          for (final e in j['evenements'] as List)
            StatutCommande.depuis(
                    (e as Map<String, dynamic>)['statut'] as String):
                _date(e['date']),
        },
      );

  int get nombreArticles => lignes.fold(0, (s, l) => s + l.quantite);
  String get libellePaiement =>
      paiement == 'mobile_money' ? 'Mobile Money' : 'Espèces';
}

/// Une page de résultats et l'existence d'une suivante.
class PageResultats<T> {
  final List<T> elements;
  final bool suite;
  const PageResultats(this.elements, this.suite);
}
