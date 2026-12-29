import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/commandes_manager.dart';
import '../models/commande.dart';
import '../services/api_demo.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/code_remise.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'adresses.dart';
import 'commandes.dart';
import 'confirmation.dart';
import 'validation.dart';

/// Détail et suivi d'une commande. Actualisé par [CommandesManager].
class SuiviCommandeScreen extends StatefulWidget {
  final String reference;
  const SuiviCommandeScreen({super.key, required this.reference});

  /// Commande à l'écran : inutile d'annoncer ses changements d'étape.
  static String? affichee;

  @override
  State<SuiviCommandeScreen> createState() => _SuiviCommandeScreenState();
}

class _SuiviCommandeScreenState extends State<SuiviCommandeScreen> {
  bool _demoEnCours = false;

  @override
  void initState() {
    super.initState();
    SuiviCommandeScreen.affichee = widget.reference;
    WidgetsBinding.instance
        .addPostFrameCallback((_) => CommandesManager.instance.charger());
  }

  @override
  void dispose() {
    if (SuiviCommandeScreen.affichee == widget.reference) {
      SuiviCommandeScreen.affichee = null;
    }
    super.dispose();
  }

  Future<void> _simulerRemise(ApiDemo api, Commande c) async {
    setState(() => _demoEnCours = true);
    try {
      await api.simulerRemise(c.reference, c.pin!);
      await CommandesManager.instance.charger();
    } on ApiException catch (e) {
      if (mounted) afficherErreur(context, e);
    }
    if (mounted) setState(() => _demoEnCours = false);
  }

  @override
  Widget build(BuildContext context) {
    final m = CommandesManager.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final c = m.trouver(widget.reference);
        final api = BaristaApi.instance;
        return Scaffold(
          appBar: barreTitre(context, 'Suivi de commande'),
          body: c == null
              ? (m.erreur != null
                  ? EtatErreur(erreur: m.erreur!, onReessayer: m.charger)
                  : ListView(
                      padding: const EdgeInsets.all(Dim.marge),
                      children: const [
                          Squelette(hauteur: 130),
                          SizedBox(height: 14),
                          Squelette(hauteur: 190),
                          SizedBox(height: 14),
                          Squelette(hauteur: 240)
                        ]))
              : RefreshIndicator(
                  color: AppColors.blanc,
                  backgroundColor: AppColors.rouge,
                  onRefresh: m.charger,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                              Dim.marge, 8, Dim.marge, 28),
                          children: [
                            _Entete(c),
                            if (m.erreur != null)
                              Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(
                                      'Actualisation impossible. Dernier état connu.',
                                      textAlign: TextAlign.center,
                                      style: AppTextes.legende
                                          .copyWith(color: AppColors.attente))),
                            const SizedBox(height: 14),
                            CarteCodeRemise(c),
                            if (api is ApiDemo &&
                                c.statut == StatutCommande.enLivraison &&
                                c.pin != null) ...[
                              const SizedBox(height: 10),
                              BoutonSecondaire(
                                  _demoEnCours
                                      ? 'Validation…'
                                      : 'Démo : simuler la remise au livreur',
                                  couleur: AppColors.attente,
                                  onPressed: _demoEnCours
                                      ? null
                                      : () => _simulerRemise(api, c)),
                            ],
                            AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              child: c.livreur == null
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: _CarteLivreur(c.livreur!)),
                            ),
                            const SizedBox(height: 14),
                            _Etapes(c),
                            _titre('Articles'),
                            Carte(
                              child: Column(children: [
                                for (final l in c.lignes)
                                  LigneArticle(
                                      nom: l.nom,
                                      detail: '${l.format} · ${l.volume}',
                                      quantite: l.quantite,
                                      total: l.sousTotal,
                                      visuel: l.visuel,
                                      image: l.image),
                                const Divider(
                                    height: 22, color: AppColors.bordure),
                                LigneMontant('Sous-total', fcfa(c.sousTotal)),
                                LigneMontant(
                                    'Livraison',
                                    c.fraisLivraison == 0
                                        ? 'Gratuite'
                                        : fcfa(c.fraisLivraison)),
                                LigneMontant('Paiement à la réception',
                                    nomPaiement(c.paiement)),
                                const SizedBox(height: 4),
                                LigneMontant('Total', fcfa(c.total),
                                    fort: true),
                              ]),
                            ),
                            _titre('Lieu de réception'),
                            Carte(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      PastilleIcone(
                                          iconeAdresse(c.adresse.type)),
                                      const SizedBox(width: 14),
                                      Expanded(child: ResumeAdresse(c.adresse))
                                    ]),
                                    if (c.note.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Text('« ${c.note} »',
                                          style: AppTextes.secondaire)
                                    ],
                                  ]),
                            ),
                            if (!c.statut.active) ...[
                              const SizedBox(height: 20),
                              BoutonPrincipal('Commander à nouveau',
                                  icone: AppIcone.repeter,
                                  onPressed: () => recommander(context, c))
                            ],
                          ]),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _titre(String t) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Semantics(header: true, child: Text(t, style: AppTextes.titre)));
}

class _Entete extends StatelessWidget {
  final Commande c;
  const _Entete(this.c);

  @override
  Widget build(BuildContext context) {
    final (couleur, fond, icone) = EtiquetteStatut.style(c.statut);
    return Carte(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        AnimatedSwitcher(
          duration:
              Duration(milliseconds: animationsReduites(context) ? 0 : 350),
          transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                  position: Tween(begin: const Offset(0, .15), end: Offset.zero)
                      .animate(a),
                  child: child)),
          child: Row(key: ValueKey(c.statut), children: [
            PastilleIcone(icone, couleur: couleur, fond: fond, taille: 54),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        liveRegion: true,
                        child: Text(c.statut.libelle,
                            style: AppTextes.titre.copyWith(color: couleur))),
                    const SizedBox(height: 3),
                    Text(c.statut.detail, style: AppTextes.corps),
                  ]),
            ),
          ]),
        ),
        if (c.statut != StatutCommande.annulee) ...[
          const SizedBox(height: 18),
          ProgressionCommande(c.statut)
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text(c.reference, style: AppTextes.legende)),
          Text('${dateCourte(c.date)} à ${heure(c.date)}',
              style: AppTextes.legende),
        ]),
      ]),
    );
  }
}

class _CarteLivreur extends StatelessWidget {
  final Livreur l;
  const _CarteLivreur(this.l);

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const PastilleIcone(AppIcone.livraison,
              couleur: AppColors.info, fond: AppColors.infoFond, taille: 48),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Votre livreur', style: AppTextes.legende),
              Text(l.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.sousTitre),
              Text(l.telephone, style: AppTextes.secondaire),
            ]),
          ),
          BoutonIcone(AppIcone.copier,
              label: 'Copier le numéro du livreur',
              fond: AppColors.surfaceHaute, onPressed: () async {
            await Clipboard.setData(ClipboardData(text: l.telephone));
            if (context.mounted) {
              afficherMessage(context, 'Numéro copié', icone: AppIcone.copier);
            }
          }),
        ]),
      );
}

class _Etapes extends StatelessWidget {
  final Commande c;
  const _Etapes(this.c);

  @override
  Widget build(BuildContext context) {
    final etapes = c.statut == StatutCommande.annulee
        ? c.evenements.keys.toList()
        : StatutCommande.etapes;
    final rang = etapes.indexOf(c.statut);
    return Carte(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
      child: Column(children: [
        for (final (i, s) in etapes.indexed)
          _Etape(
              statut: s,
              date: c.evenements[s],
              faite: i <= rang,
              courante: i == rang,
              derniere: i == etapes.length - 1),
      ]),
    );
  }
}

class _Etape extends StatelessWidget {
  final StatutCommande statut;
  final DateTime? date;
  final bool faite;
  final bool courante;
  final bool derniere;
  const _Etape(
      {required this.statut,
      required this.date,
      required this.faite,
      required this.courante,
      required this.derniere});

  @override
  Widget build(BuildContext context) {
    final (couleur, _, icone) = EtiquetteStatut.style(statut);
    const duree = Duration(milliseconds: 350);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          AnimatedContainer(
            duration: duree,
            width: 32,
            height: 32,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: faite ? couleur : AppColors.surfaceHaute,
                border: Border.all(color: faite ? couleur : AppColors.bordure)),
            child: Center(
                child: Icone(
                    faite && (!courante || derniere) ? AppIcone.coche : icone,
                    taille: 17,
                    couleur: faite ? AppColors.noir : AppColors.grisTexte)),
          ),
          if (!derniere)
            Expanded(
                child: AnimatedContainer(
                    duration: duree,
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: faite && !courante ? couleur : AppColors.bordure)),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 20),
            child: Text(statut.libelle,
                style: AppTextes.corps.copyWith(
                    fontWeight: courante ? FontWeight.w700 : FontWeight.w400,
                    color: faite ? AppColors.blanc : AppColors.grisTexte)),
          ),
        ),
        if (date != null)
          Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(heure(date!), style: AppTextes.secondaire)),
      ]),
    );
  }
}
