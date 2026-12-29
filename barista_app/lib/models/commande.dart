import 'compte.dart';

enum StatutCommande {
  confirmee('confirmee', 'Confirmée', 'Votre commande est enregistrée'),
  enPreparation(
      'en_preparation', 'En préparation', 'Nous préparons vos articles'),
  enLivraison('en_livraison', 'En livraison', 'Votre livreur est en route'),
  livree('livree', 'Livrée', 'Commande remise. Bonne dégustation !'),
  annulee('annulee', 'Annulée', 'Cette commande a été annulée');

  final String code;
  final String libelle;
  final String detail;
  const StatutCommande(this.code, this.libelle, this.detail);

  static StatutCommande depuis(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => confirmee);

  static const etapes = [confirmee, enPreparation, enLivraison, livree];
  bool get active => this != livree && this != annulee;
}

/// Ligne figée au moment de l'achat : elle ne suit pas les évolutions du catalogue.
class LigneCommande {
  final String formatId;
  final String nom;
  final String marque;
  final String format;
  final String volume;
  final String visuel;
  final String? image;
  final int prixUnitaire;
  final int quantite;

  const LigneCommande({
    required this.formatId,
    required this.nom,
    required this.marque,
    required this.format,
    required this.volume,
    required this.visuel,
    required this.image,
    required this.prixUnitaire,
    required this.quantite,
  });

  factory LigneCommande.fromJson(Map<String, dynamic> j) => LigneCommande(
        formatId: j['format_id'] as String,
        nom: j['nom'] as String,
        marque: j['marque'] as String,
        format: j['format'] as String,
        volume: j['volume'] as String,
        visuel: j['visuel'] as String,
        image: j['image'] as String?,
        prixUnitaire: j['prix_unitaire'] as int,
        quantite: j['quantite'] as int,
      );

  int get sousTotal => prixUnitaire * quantite;
}

class Livreur {
  final String nom;
  final String telephone;
  const Livreur({required this.nom, required this.telephone});

  factory Livreur.fromJson(Map<String, dynamic> j) =>
      Livreur(nom: j['nom'] as String, telephone: j['telephone'] as String);
}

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
  final Livreur? livreur;

  /// Date de passage à chaque étape.
  final Map<StatutCommande, DateTime> evenements;

  /// Code à communiquer au livreur. `null` dès qu'il est consommé ou annulé.
  final String? pin;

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
    required this.livreur,
    required this.evenements,
    required this.pin,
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
        livreur: j['livreur'] == null
            ? null
            : Livreur.fromJson(j['livreur'] as Map<String, dynamic>),
        evenements: {
          for (final e in j['evenements'] as List)
            StatutCommande.depuis(
                    (e as Map<String, dynamic>)['statut'] as String):
                _date(e['date']),
        },
        pin: j['pin'] as String?,
      );

  int get nombreArticles => lignes.fold(0, (s, l) => s + l.quantite);
}

/// Ce que l'application envoie pour commander. Le serveur recalcule les prix ;
/// [totalAttendu] lui permet de refuser si le client a vu un autre montant.
class BrouillonCommande {
  final String cleIdempotence;
  final String adresseId;
  final String paiement;
  final String note;
  final int totalAttendu;
  final Map<String, int> quantites;

  const BrouillonCommande({
    required this.cleIdempotence,
    required this.adresseId,
    required this.paiement,
    required this.note,
    required this.totalAttendu,
    required this.quantites,
  });

  Map<String, dynamic> toJson() => {
        'cle_idempotence': cleIdempotence,
        'adresse_id': adresseId,
        'paiement': paiement,
        'note': note,
        'total_attendu': totalAttendu,
        'lignes': [
          for (final e in quantites.entries)
            {'format_id': e.key, 'quantite': e.value},
        ],
      };
}
