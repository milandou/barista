import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../models/commande.dart';
import '../models/compte.dart';
import '../models/produit.dart';
import 'barista_api.dart';

/// Backend simulé, utilisé uniquement sans `API_URL`.
///
/// Il joue le rôle du serveur (prix, statuts, PIN) en mémoire : rien n'est
/// envoyé ni conservé, et tout mot de passe est accepté.
class ApiDemo extends BaristaApi {
  final Duration latence;
  final DateTime Function() horloge;
  ApiDemo(
      {this.latence = const Duration(milliseconds: 450),
      this.horloge = DateTime.now});

  final _alea = Random.secure();
  final List<Adresse> _adresses = [];
  final List<_CommandeDemo> _commandes = [];
  Catalogue? _catalogue;

  Future<void> _attendre() =>
      latence == Duration.zero ? Future.value() : Future.delayed(latence);

  String _hex(int n) =>
      List.generate(n, (_) => _alea.nextInt(16).toRadixString(16)).join();

  @override
  Future<Session> connexion(String telephone, String motDePasse) =>
      inscription('Client démo', telephone, motDePasse);

  @override
  Future<Session> inscription(
      String nom, String telephone, String motDePasse) async {
    await _attendre();
    _adresses.clear();
    _commandes.clear();
    return Session(
        jeton: _hex(64),
        utilisateur: Utilisateur(nom: nom, telephone: telephone));
  }

  @override
  Future<void> deconnexion() async {}

  @override
  Future<Utilisateur> modifierProfil(Utilisateur u) async {
    await _attendre();
    return u;
  }

  @override
  Future<Catalogue> catalogue() async {
    await _attendre();
    return _catalogue ??= Catalogue.fromJson({
      ...jsonDecode(
              await rootBundle.loadString('assets/data/catalogue_demo.json'))
          as Map<String, dynamic>,
      'livraison': {'frais': 0},
      'paiements': [
        {
          'id': 'especes',
          'nom': 'Espèces',
          'description': 'À régler au livreur, à la réception',
          'icone': 'billet'
        },
        {
          'id': 'mobile_money',
          'nom': 'Mobile Money',
          'description': 'Transfert au livreur, à la réception',
          'icone': 'mobile'
        },
      ],
    });
  }

  @override
  Future<List<Adresse>> adresses() async {
    await _attendre();
    return List.of(_adresses);
  }

  @override
  Future<Adresse> enregistrerAdresse(Adresse a) async {
    await _attendre();
    final r = Adresse(
        id: a.id.isEmpty ? _hex(32) : a.id,
        type: a.type,
        libelle: a.libelle,
        quartier: a.quartier,
        detail: a.detail,
        telephone: a.telephone);
    final i = _adresses.indexWhere((x) => x.id == r.id);
    i < 0 ? _adresses.add(r) : _adresses[i] = r;
    return r;
  }

  @override
  Future<void> supprimerAdresse(String id) async {
    await _attendre();
    _adresses.removeWhere((a) => a.id == id);
  }

  @override
  Future<List<Commande>> commandes() async {
    await _attendre();
    return [for (final c in _commandes.reversed) c.vue(horloge())];
  }

  _CommandeDemo _trouver(String reference) =>
      _commandes.firstWhere((c) => c.reference == reference,
          orElse: () => throw const ApiException(
              'commande_introuvable', 'Commande introuvable.'));

  @override
  Future<Commande> commande(String reference) async {
    await _attendre();
    return _trouver(reference).vue(horloge());
  }

  @override
  Future<Commande> commander(BrouillonCommande b) async {
    final cat = await catalogue();
    for (final c in _commandes) {
      if (c.cle == b.cleIdempotence) return c.vue(horloge());
    }
    final lignes = <LigneCommande>[];
    for (final p in cat.produits) {
      for (final f in p.formats) {
        final q = b.quantites[f.id];
        if (q == null) continue;
        if (!p.formatDisponible(f)) {
          throw ApiException('article_indisponible',
              '${p.nom} (${f.nom}) n\'est plus disponible.');
        }
        lignes.add(LigneCommande(
          formatId: f.id,
          nom: p.nom,
          marque: p.marque,
          format: f.nom,
          volume: f.volume,
          visuel: p.visuel,
          image: p.image,
          prixUnitaire: cat.prixDe(p, f, horloge()),
          quantite: q,
        ));
      }
    }
    final sousTotal = lignes.fold<int>(0, (s, l) => s + l.sousTotal);
    if (lignes.isEmpty || sousTotal + cat.fraisLivraison != b.totalAttendu) {
      throw const ApiException('total_modifie',
          'Les prix ont changé. Vérifiez le nouveau total avant de confirmer.');
    }
    String pin;
    do {
      pin = _alea.nextInt(1000000).toString().padLeft(6, '0');
    } while (_commandes.any((c) => c.pin == pin));
    final c = _CommandeDemo(
      reference: 'CMD-${_hex(8).toUpperCase()}',
      cle: b.cleIdempotence,
      creee: horloge(),
      lignes: lignes,
      sousTotal: sousTotal,
      frais: cat.fraisLivraison,
      paiement: b.paiement,
      note: b.note,
      adresse: _adresses.firstWhere((a) => a.id == b.adresseId,
          orElse: () => throw const ApiException(
              'adresse_introuvable', 'Adresse introuvable.')),
      pin: pin,
    );
    _commandes.add(c);
    return c.vue(horloge());
  }

  /// Joue la remise que fera l'application livreur : le code est consommé.
  Future<void> simulerRemise(String reference, String pin) async {
    await _attendre();
    final c = _trouver(reference);
    if (c.pin == null) {
      throw const ApiException(
          'pin_deja_utilise', 'Ce code a déjà été utilisé.');
    }
    if (c.pin != pin) {
      throw const ApiException('pin_incorrect', 'Code incorrect.');
    }
    c.pin = null;
    c.livree = horloge();
  }
}

class _CommandeDemo {
  static const _preparation = Duration(seconds: 15);
  static const _depart = Duration(seconds: 40);

  final String reference;
  final String cle;
  final DateTime creee;
  final List<LigneCommande> lignes;
  final int sousTotal;
  final int frais;
  final String paiement;
  final String note;
  final Adresse adresse;
  String? pin;
  DateTime? livree;

  _CommandeDemo({
    required this.reference,
    required this.cle,
    required this.creee,
    required this.lignes,
    required this.sousTotal,
    required this.frais,
    required this.paiement,
    required this.note,
    required this.adresse,
    required this.pin,
  });

  /// Les étapes avancent avec le temps ; la livraison attend le code PIN.
  Commande vue(DateTime maintenant) {
    final age = maintenant.difference(creee);
    final evts = {
      StatutCommande.confirmee: creee,
      if (age >= _preparation)
        StatutCommande.enPreparation: creee.add(_preparation),
      if (age >= _depart) StatutCommande.enLivraison: creee.add(_depart),
      if (livree != null) StatutCommande.livree: livree!,
    };
    return Commande(
      reference: reference,
      date: creee,
      statut: evts.keys.last,
      lignes: lignes,
      sousTotal: sousTotal,
      fraisLivraison: frais,
      total: sousTotal + frais,
      paiement: paiement,
      adresse: adresse,
      note: note,
      livreur: age >= _depart
          ? const Livreur(nom: 'Livreur démo', telephone: '00 000 00 00')
          : null,
      evenements: evts,
      pin: pin,
    );
  }
}
