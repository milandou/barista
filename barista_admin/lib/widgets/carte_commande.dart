import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../managers/livreurs_manager.dart';
import '../models/commande.dart';
import '../models/compte.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import 'communs.dart';
import 'icone.dart';

/// Action qui fait avancer une commande, ou `null` si elle ne dépend plus de
/// la boutique (en livraison, seul le code du client la termine).
(String, AppIcone)? actionSuivante(Commande c) => switch (c.statut) {
      StatutCommande.confirmee => ('Préparer', AppIcone.boisson),
      StatutCommande.enPreparation => (
          c.livreur == null ? 'Confier à un livreur' : 'Remettre au livreur',
          AppIcone.livraison
        ),
      _ => null,
    };

/// Exécute l'action suivante. Renvoie la commande à jour, `null` si abandon.
Future<Commande?> avancerCommande(BuildContext context, Commande c) async {
  final m = CommandesManager.instance;
  try {
    if (c.statut == StatutCommande.confirmee) {
      return await m.changerStatut(c, StatutCommande.enPreparation);
    }
    var livreurId = c.livreurId;
    if (livreurId == null) {
      livreurId = (await choisirLivreur(context))?.id;
      if (livreurId == null) return null;
    } else if (!await confirmer(context,
        titre: 'Remettre la commande ?',
        texte:
            '${c.livreur!.nom} part livrer ${c.client.nom}. Le client en est informé aussitôt.',
        action: 'Remettre')) {
      return null;
    }
    return await m.changerStatut(c, StatutCommande.enLivraison,
        livreurId: livreurId);
  } on ApiException catch (e) {
    if (context.mounted) afficherErreur(context, e);
    return null;
  }
}

/// Feuille de choix parmi les livreurs actifs.
Future<Livreur?> choisirLivreur(BuildContext context, {String? actuel}) {
  final m = LivreursManager.instance..charger();
  return showModalBottomSheet<Livreur>(
    context: context,
    isScrollControlled: true,
    builder: (context) => ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
      child: ListenableBuilder(
        listenable: m,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge,
              20 + MediaQuery.paddingOf(context).bottom),
          children: [
            const Text('Choisir un livreur', style: AppTextes.titre),
            const SizedBox(height: 14),
            if (m.actifs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                    m.charge
                        ? 'Aucun livreur actif. Ajoutez-en un dans l\'onglet Comptes.'
                        : m.erreur?.message ?? 'Chargement…',
                    textAlign: TextAlign.center,
                    style: AppTextes.secondaire),
              ),
            for (final l in m.actifs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Carte(
                  couleur: AppColors.surfaceHaute,
                  bordure:
                      l.id == actuel ? AppColors.rougeVif : AppColors.bordure,
                  onTap: () => Navigator.pop(context, l),
                  child: Row(children: [
                    const PastilleIcone(AppIcone.livraison,
                        couleur: AppColors.info, fond: AppColors.infoFond),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(l.nom, style: AppTextes.sousTitre),
                          Text(
                              l.enCours == 0
                                  ? 'Disponible'
                                  : '${pluriel(l.enCours, 'livraison')} en cours',
                              style: AppTextes.secondaire),
                        ])),
                    const Icone(AppIcone.chevronDroite,
                        taille: 18, couleur: AppColors.grisTexte),
                  ]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class CarteCommande extends StatefulWidget {
  final Commande commande;
  final VoidCallback onTap;

  /// Propose l'action suivante directement sur la carte.
  final bool avecAction;
  const CarteCommande(
      {super.key,
      required this.commande,
      required this.onTap,
      this.avecAction = false});

  @override
  State<CarteCommande> createState() => _CarteCommandeState();
}

class _CarteCommandeState extends State<CarteCommande> {
  bool _envoi = false;

  Future<void> _avancer() async {
    setState(() => _envoi = true);
    await avancerCommande(context, widget.commande);
    if (mounted) setState(() => _envoi = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.commande;
    final action = widget.avecAction ? actionSuivante(c) : null;
    final (couleur, _, _) = EtiquetteStatut.style(c.statut);
    return Carte(
      bordure: c.statut == StatutCommande.confirmee && widget.avecAction
          ? couleur.withAlpha(130)
          : AppColors.bordure,
      onTap: widget.onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(c.client.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.sousTitre)),
          const SizedBox(width: 8),
          EtiquetteStatut(c.statut),
        ]),
        const SizedBox(height: 4),
        Text('${c.reference} · ${depuis(c.date)}', style: AppTextes.legende),
        const SizedBox(height: 12),
        Text(
            c.lignes
                .map((l) => '${l.quantite}\u00A0×\u00A0${l.nom}')
                .join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextes.corps),
        const SizedBox(height: 10),
        Row(children: [
          const Icone(AppIcone.position,
              taille: 16, couleur: AppColors.grisTexte),
          const SizedBox(width: 6),
          Expanded(
              child: Text(
                  c.livreur == null
                      ? c.adresse.quartier
                      : '${c.adresse.quartier} · ${c.livreur!.nom}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.secondaire)),
          const SizedBox(width: 10),
          Text(fcfa(c.total), style: AppTextes.sousTitre),
        ]),
        if (action != null) ...[
          const SizedBox(height: 14),
          BoutonPrincipal(action.$1,
              icone: action.$2, chargement: _envoi, onPressed: _avancer),
        ],
      ]),
    );
  }
}
