import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../managers/panier_manager.dart';
import '../models/commande.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'navigation_principale.dart';

/// Remet une ancienne commande au panier et signale ce qui n'est plus vendu.
void recommander(BuildContext context, Commande c) {
  final absents = PanierManager.instance.recommander(c);
  if (absents == c.lignes.length) {
    afficherMessage(context, 'Ces articles ne sont plus disponibles.',
        icone: AppIcone.alerte, couleur: AppColors.attente);
    return;
  }
  ouvrirPanier(context);
  if (absents > 0) {
    afficherMessage(context,
        '${pluriel(absents, 'article')} indisponible${absents > 1 ? 's' : ''}, le reste est au panier.',
        icone: AppIcone.alerte, couleur: AppColors.attente);
  }
}

class CommandesScreen extends StatelessWidget {
  const CommandesScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: SafeArea(
          bottom: false,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(Dim.marge, 18, Dim.marge, 8),
                child: Semantics(
                    header: true,
                    child:
                        const Text('Mes commandes', style: AppTextes.ecran))),
            ListenableBuilder(
              listenable: CommandesManager.instance,
              builder: (context, _) {
                final n = CommandesManager.instance.actives.length;
                return TabBar(
                  labelColor: AppColors.blanc,
                  unselectedLabelColor: AppColors.grisTexte,
                  labelStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w700),
                  unselectedLabelStyle:
                      const TextStyle(fontFamily: 'Inter', fontSize: 14),
                  indicatorColor: AppColors.rougeVif,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: AppColors.bordure,
                  tabs: [
                    Tab(text: n == 0 ? 'En cours' : 'En cours ($n)'),
                    const Tab(text: 'Historique')
                  ],
                );
              },
            ),
            const Expanded(
                child: TabBarView(children: [
              ListeCommandes(actives: true),
              ListeCommandes(actives: false)
            ])),
          ]),
        ),
      );
}

class ListeCommandes extends StatelessWidget {
  final bool actives;
  const ListeCommandes({super.key, required this.actives});

  @override
  Widget build(BuildContext context) {
    final m = CommandesManager.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        if (!m.charge) {
          if (m.erreur != null) {
            return EtatErreur(erreur: m.erreur!, onReessayer: m.charger);
          }
          return ListView(
              padding: const EdgeInsets.all(Dim.marge),
              children: const [
                Squelette(hauteur: 170),
                SizedBox(height: 14),
                Squelette(hauteur: 170)
              ]);
        }
        final l = actives ? m.actives : m.terminees;
        if (l.isEmpty) {
          return EtatVide(
            icone: actives ? AppIcone.livraison : AppIcone.commande,
            titre:
                actives ? 'Aucune commande en cours' : 'Aucune commande passée',
            texte: actives
                ? 'Dès que vous commandez, le suivi et le code de remise s\'affichent ici.'
                : 'Vos commandes livrées apparaîtront ici, prêtes à être recommandées.',
            action: 'Commander',
            onAction: () => NavigationPrincipale.aller(context, 1),
          );
        }
        return RefreshIndicator(
          color: AppColors.blanc,
          backgroundColor: AppColors.rouge,
          onRefresh: m.charger,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(Dim.marge, 16, Dim.marge, 28),
            itemCount: l.length,
            separatorBuilder: (context, i) => const SizedBox(height: 14),
            itemBuilder: (context, i) => Apparition(
                key: ValueKey(l[i].reference),
                rang: i,
                child: CarteCommande(l[i])),
          ),
        );
      },
    );
  }
}

class CarteCommande extends StatelessWidget {
  final Commande c;
  const CarteCommande(this.c, {super.key});

  @override
  Widget build(BuildContext context) => Carte(
        onTap: () => ouvrirSuivi(context, c.reference),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.reference, style: AppTextes.sousTitre),
                    const SizedBox(height: 2),
                    Text('${dateCourte(c.date)} à ${heure(c.date)}',
                        style: AppTextes.legende),
                  ]),
            ),
            EtiquetteStatut(c.statut),
          ]),
          if (c.statut.active) ...[
            const SizedBox(height: 14),
            ProgressionCommande(c.statut)
          ],
          const SizedBox(height: 14),
          Row(children: [
            for (final l in c.lignes.take(3))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SizedBox(
                    width: 50,
                    height: 50,
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Vitrine(
                            visuel: l.visuel,
                            image: l.image,
                            marge: const EdgeInsets.all(3)))),
              ),
            if (c.lignes.length > 3)
              Text('+${c.lignes.length - 3}', style: AppTextes.secondaire),
            const SizedBox(width: 8),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(pluriel(c.nombreArticles, 'article'),
                    style: AppTextes.legende),
                const SizedBox(height: 2),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(fcfa(c.total),
                        style: AppTextes.sousTitre.copyWith(fontSize: 17))),
              ]),
            ),
          ]),
          if (!c.statut.active) ...[
            const SizedBox(height: 14),
            BoutonSecondaire('Commander à nouveau',
                icone: AppIcone.repeter,
                onPressed: () => recommander(context, c))
          ],
        ]),
      );
}

/// Barre à quatre segments, animée à chaque étape franchie.
class ProgressionCommande extends StatelessWidget {
  final StatutCommande statut;
  const ProgressionCommande(this.statut, {super.key});

  @override
  Widget build(BuildContext context) {
    final rang = StatutCommande.etapes.indexOf(statut);
    return Semantics(
      label: 'Étape ${rang + 1} sur 4',
      child: Row(children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder(
                tween: Tween<double>(end: i <= rang ? 1 : 0),
                duration: Duration(
                    milliseconds: animationsReduites(context) ? 0 : 450),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 5,
                    color: statut == StatutCommande.livree
                        ? AppColors.succes
                        : AppColors.rougeVif,
                    backgroundColor: AppColors.bordure),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
