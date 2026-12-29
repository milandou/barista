import 'dart:async';

import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../models/commande.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_commande.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';

Future<void> ouvrirCommande(BuildContext context, Commande c) =>
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailCommandeScreen(commande: c)));

class DetailCommandeScreen extends StatefulWidget {
  final Commande commande;
  const DetailCommandeScreen({super.key, required this.commande});

  @override
  State<DetailCommandeScreen> createState() => _DetailCommandeScreenState();
}

class _DetailCommandeScreenState extends State<DetailCommandeScreen> {
  late Commande _c = widget.commande;
  Timer? _minuteur;
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _actualiser();
    _minuteur = Timer.periodic(CommandesManager.intervalle, (_) {
      if (_c.statut.active) _actualiser();
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _actualiser() async {
    if (_envoi) return;
    try {
      final c = await AdminApi.instance.commande(_c.reference);
      if (mounted && !_envoi) setState(() => _c = c);
    } on ApiException {
      // La commande déjà affichée reste lisible ; prochain essai automatique.
    }
  }

  Future<void> _executer(Future<Commande?> Function() action) async {
    setState(() => _envoi = true);
    Commande? r;
    try {
      r = await action();
    } on ApiException catch (e) {
      if (mounted) afficherErreur(context, e);
    }
    if (!mounted) return;
    setState(() {
      _envoi = false;
      if (r != null) _c = r;
    });
    if (r == null) _actualiser();
  }

  Future<Commande?> _annuler() async {
    if (!await confirmer(context,
        titre: 'Annuler la commande ?',
        texte:
            '${_c.client.nom} verra sa commande annulée et son code ne sera plus valable. Cette action est définitive.',
        action: 'Annuler la commande')) {
      return null;
    }
    return CommandesManager.instance.changerStatut(_c, StatutCommande.annulee);
  }

  Future<Commande?> _changerLivreur() async {
    final l = await choisirLivreur(context, actuel: _c.livreurId);
    if (l == null || l.id == _c.livreurId) return null;
    return CommandesManager.instance.attribuer(_c, l.id);
  }

  @override
  Widget build(BuildContext context) {
    final action = actionSuivante(_c);
    return Scaffold(
      appBar: barreTitre(context, _c.reference),
      body: Colonne(
        child: RefreshIndicator(
          onRefresh: _actualiser,
          color: AppColors.rougeVif,
          backgroundColor: AppColors.surfaceHaute,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
            children: [
              _Etat(_c),
              const SizedBox(height: 14),
              Carte(
                child: Column(children: [
                  LigneContact(
                      icone: AppIcone.profil,
                      role: 'Client',
                      nom: _c.client.nom,
                      telephone: _c.client.telephone),
                  const Divider(height: 28),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const PastilleIcone(AppIcone.position),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(_c.adresse.libelle, style: AppTextes.legende),
                          Text(_c.adresse.quartier, style: AppTextes.sousTitre),
                          Text(_c.adresse.detail, style: AppTextes.secondaire),
                          if (_c.adresse.telephone != _c.client.telephone)
                            Text('Sur place : ${_c.adresse.telephone}',
                                style: AppTextes.secondaire),
                        ])),
                  ]),
                  if (_c.note.isNotEmpty) ...[
                    const Divider(height: 28),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PastilleIcone(AppIcone.info,
                              couleur: AppColors.attente,
                              fond: AppColors.attenteFond),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                const Text('Message du client',
                                    style: AppTextes.legende),
                                Text(_c.note, style: AppTextes.corps),
                              ])),
                        ]),
                  ],
                ]),
              ),
              if (_c.livreur != null || _c.statut.active) ...[
                const SizedBox(height: 14),
                Carte(
                  child: Column(children: [
                    if (_c.livreur != null)
                      LigneContact(
                          icone: AppIcone.livraison,
                          role: 'Livreur',
                          nom: _c.livreur!.nom,
                          telephone: _c.livreur!.telephone,
                          couleur: AppColors.info,
                          fond: AppColors.infoFond)
                    else
                      const Row(children: [
                        PastilleIcone(AppIcone.livraison,
                            couleur: AppColors.info, fond: AppColors.infoFond),
                        SizedBox(width: 14),
                        Expanded(
                            child: Text('Aucun livreur attribué',
                                style: AppTextes.secondaire)),
                      ]),
                    if (_c.statut.active) ...[
                      const SizedBox(height: 14),
                      BoutonSecondaire(
                          _c.livreur == null
                              ? 'Attribuer un livreur'
                              : 'Changer de livreur',
                          onPressed:
                              _envoi ? null : () => _executer(_changerLivreur)),
                    ],
                  ]),
                ),
              ],
              const TitreSection('Articles',
                  padding: EdgeInsets.fromLTRB(0, 24, 0, 10)),
              Carte(
                child: Column(children: [
                  for (final l in _c.lignes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(children: [
                        SizedBox.square(
                            dimension: 48,
                            child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Vitrine(
                                    visuel: l.visuel,
                                    image: l.image,
                                    marge: const EdgeInsets.all(4)))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('${l.quantite} × ${l.nom}',
                                  style: AppTextes.sousTitre),
                              Text('${l.format} · ${l.volume}',
                                  style: AppTextes.legende),
                            ])),
                        const SizedBox(width: 8),
                        Text(fcfa(l.sousTotal), style: AppTextes.corps),
                      ]),
                    ),
                  const Divider(height: 8),
                  const SizedBox(height: 8),
                  LigneMontant('Sous-total', fcfa(_c.sousTotal)),
                  LigneMontant(
                      'Livraison',
                      _c.fraisLivraison == 0
                          ? 'Gratuite'
                          : fcfa(_c.fraisLivraison)),
                  LigneMontant('Paiement à la réception', _c.libellePaiement),
                  LigneMontant('Total', fcfa(_c.total), fort: true),
                ]),
              ),
              if (_c.statut.active) ...[
                const SizedBox(height: 18),
                BoutonSecondaire('Annuler la commande',
                    couleur: AppColors.rougeVif,
                    onPressed: _envoi ? null : () => _executer(_annuler)),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: action == null
          ? null
          : BarreBasse(
              child: BoutonPrincipal(
                  _c.statut == StatutCommande.confirmee
                      ? 'Commencer la préparation'
                      : action.$1,
                  icone: action.$2,
                  chargement: _envoi,
                  onPressed: () =>
                      _executer(() => avancerCommande(context, _c)))),
    );
  }
}

/// Étape en cours et heures de passage.
class _Etat extends StatelessWidget {
  final Commande c;
  const _Etat(this.c);

  String get _detail => switch (c.statut) {
        StatutCommande.confirmee => 'À préparer. Reçue ${depuis(c.date)}.',
        StatutCommande.enPreparation =>
          'Une fois prête, confiez-la à un livreur.',
        StatutCommande.enLivraison => c.pinBloque
            ? 'Trop de codes erronés : la remise est bloquée 15 minutes.'
            : 'Le livreur la termine avec le code donné par le client.',
        StatutCommande.livree => 'Remise confirmée par le code du client.',
        StatutCommande.annulee => 'Cette commande a été annulée.',
      };

  @override
  Widget build(BuildContext context) {
    final (couleur, fond, icone) = EtiquetteStatut.style(c.statut);
    final etapes = c.statut == StatutCommande.annulee
        ? c.evenements.keys.toList()
        : StatutCommande.etapes;
    return Carte(
      child: Column(children: [
        Row(children: [
          PastilleIcone(icone, couleur: couleur, fond: fond, taille: 52),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(c.statut.libelle,
                    style: AppTextes.titre.copyWith(color: couleur)),
                const SizedBox(height: 2),
                Text(_detail,
                    style: AppTextes.secondaire.copyWith(
                        color: c.pinBloque ? AppColors.attente : null)),
              ])),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final s in etapes)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(children: [
                  Container(
                      height: 4,
                      decoration: BoxDecoration(
                          color: c.evenements.containsKey(s)
                              ? couleur
                              : AppColors.bordure,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 6),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.etape, style: AppTextes.legende)),
                  Text(c.evenements[s] == null ? '–' : heure(c.evenements[s]!),
                      style:
                          AppTextes.legende.copyWith(color: AppColors.blanc)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}
