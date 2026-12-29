import 'package:flutter/material.dart';

import '../managers/livraisons_manager.dart';
import '../models/commande.dart';
import '../screens/code_client.dart';
import '../services/livreur_api.dart';
import '../services/telephone.dart';
import '../theme/app_theme.dart';
import 'communs.dart';
import 'icone.dart';

/// Action qui fait avancer la livraison, ou `null` si elle attend la boutique.
(String, AppIcone)? actionLivraison(Commande c) => switch (c.statut) {
      StatutCommande.enPreparation => (
          'J\'ai récupéré la commande',
          AppIcone.livraison
        ),
      StatutCommande.enLivraison => ('Saisir le code', AppIcone.bouclier),
      _ => null,
    };

/// Exécute l'action. Renvoie la livraison à jour, `null` si rien n'a changé.
Future<Commande?> avancerLivraison(BuildContext context, Commande c) async {
  if (c.statut == StatutCommande.enLivraison) {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CodeClientScreen(livraison: c)));
    return null;
  }
  if (!await confirmer(context,
      titre: 'Partir en livraison ?',
      texte:
          'Vérifiez que vous avez ${pluriel(c.nombreArticles, 'article')}. ${c.client.nom} verra votre départ dans son application.',
      action: 'Partir')) {
    return null;
  }
  try {
    return await LivraisonsManager.instance.partir(c);
  } on ApiException catch (e) {
    if (context.mounted) afficherErreur(context, e);
    LivraisonsManager.instance.charger();
    return null;
  }
}

Future<void> appelerClient(BuildContext context, String numero) async {
  if (!await Telephone.appeler(numero) && context.mounted) {
    afficherMessage(context, 'Appel impossible. Numéro : $numero',
        icone: AppIcone.alerte, couleur: AppColors.rougeVif);
  }
}

Future<void> ouvrirItineraire(BuildContext context, Adresse a) async {
  if (!await Telephone.itineraire('${a.quartier}, ${a.detail}') &&
      context.mounted) {
    afficherMessage(context, 'Aucune application de cartes disponible.',
        icone: AppIcone.alerte, couleur: AppColors.rougeVif);
  }
}

class CarteLivraison extends StatefulWidget {
  final Commande livraison;
  final VoidCallback? onTap;
  const CarteLivraison({super.key, required this.livraison, this.onTap});

  @override
  State<CarteLivraison> createState() => _CarteLivraisonState();
}

class _CarteLivraisonState extends State<CarteLivraison> {
  bool _envoi = false;

  Future<void> _avancer() async {
    setState(() => _envoi = true);
    await avancerLivraison(context, widget.livraison);
    if (mounted) setState(() => _envoi = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.livraison;
    final action = actionLivraison(c);
    final enRoute = c.statut == StatutCommande.enLivraison;
    return Carte(
      bordure: enRoute ? AppColors.info.withAlpha(130) : AppColors.bordure,
      onTap: widget.onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(c.adresse.quartier,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.titre)),
          const SizedBox(width: 8),
          EtiquetteStatut(c.statut),
        ]),
        if (c.adresse.detail.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(c.adresse.detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextes.secondaire),
        ],
        const SizedBox(height: 10),
        Text(
            '${c.client.nom} · ${pluriel(c.nombreArticles, 'article')} · ${depuis(c.evenements[StatutCommande.livree] ?? c.date)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextes.legende),
        const SizedBox(height: 10),
        Row(children: [
          Icone(
              c.paiement == 'mobile_money' ? AppIcone.mobile : AppIcone.billet,
              taille: 18,
              couleur: AppColors.grisTexte),
          const SizedBox(width: 8),
          Expanded(child: Text(c.libellePaiement, style: AppTextes.secondaire)),
          Text(fcfa(c.total), style: AppTextes.sousTitre),
        ]),
        if (enRoute) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child: BoutonSecondaire('Appeler',
                    icone: AppIcone.telephone,
                    onPressed: () =>
                        appelerClient(context, c.adresse.telephone))),
            const SizedBox(width: 10),
            Expanded(
                child: BoutonSecondaire('Itinéraire',
                    icone: AppIcone.position,
                    onPressed: () => ouvrirItineraire(context, c.adresse))),
          ]),
        ],
        if (action != null) ...[
          SizedBox(height: enRoute ? 10 : 14),
          BoutonPrincipal(action.$1,
              icone: action.$2, chargement: _envoi, onPressed: _avancer),
        ],
      ]),
    );
  }
}
