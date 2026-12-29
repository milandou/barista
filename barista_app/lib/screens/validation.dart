import 'dart:math';

import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/commandes_manager.dart';
import '../managers/panier_manager.dart';
import '../managers/preferences_manager.dart';
import '../managers/utilisateur_manager.dart';
import '../models/commande.dart';
import '../models/compte.dart';
import '../models/produit.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'adresses.dart';
import 'confirmation.dart';
import 'panier.dart';

/// Livraison, paiement et récapitulatif sur un seul écran.
class ValidationScreen extends StatefulWidget {
  const ValidationScreen({super.key});

  @override
  State<ValidationScreen> createState() => _ValidationScreenState();
}

class _ValidationScreenState extends State<ValidationScreen> {
  final _note = TextEditingController();
  String? _adresseId = PreferencesManager.instance.adressePreferee;
  String? _paiementId = PreferencesManager.instance.paiementPrefere;
  bool _envoi = false;

  /// Une même tentative garde sa clé : un renvoi après coupure réseau ne crée
  /// pas une deuxième commande. Tout changement de contenu la renouvelle.
  String _cle = '';
  String _contenu = '';

  @override
  void initState() {
    super.initState();
    final m = UtilisateurManager.instance;
    if (!m.adressesChargees) {
      WidgetsBinding.instance.addPostFrameCallback((_) => m.chargerAdresses());
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Adresse? get _adresse {
    final l = UtilisateurManager.instance.adresses;
    return l.where((a) => a.id == _adresseId).firstOrNull ?? l.firstOrNull;
  }

  MoyenPaiement? get _paiement {
    final l = CatalogueManager.instance.catalogue?.paiements ??
        const <MoyenPaiement>[];
    return l.where((p) => p.id == _paiementId).firstOrNull ?? l.firstOrNull;
  }

  Future<void> _ajouterAdresse() async {
    final a = await saisirAdresse(context);
    if (a != null && mounted) setState(() => _adresseId = a.id);
  }

  Future<void> _confirmer(Adresse a, MoyenPaiement p) async {
    if (_envoi) return;
    final panier = PanierManager.instance;
    final contenu =
        '${a.id}|${p.id}|${_note.text.trim()}|${panier.totalPrix}|${panier.quantites}';
    if (contenu != _contenu) {
      final alea = Random.secure();
      _cle =
          List.generate(32, (_) => alea.nextInt(16).toRadixString(16)).join();
      _contenu = contenu;
    }
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      final c = await CommandesManager.instance.commander(BrouillonCommande(
        cleIdempotence: _cle,
        adresseId: a.id,
        paiement: p.id,
        note: _note.text.trim(),
        totalAttendu: panier.totalPrix,
        quantites: panier.quantites,
      ));
      PreferencesManager.instance.modifier(() {
        PreferencesManager.instance
          ..adressePreferee = a.id
          ..paiementPrefere = p.id;
      });
      if (!mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
              builder: (_) => ConfirmationScreen(reference: c.reference)),
          (r) => r.isFirst);
    } on ApiException catch (e) {
      // Prix ou stock changés : on recharge pour montrer la situation réelle.
      if (e.code == 'total_modifie' || e.code == 'article_indisponible') {
        await CatalogueManager.instance.charger();
      }
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = UtilisateurManager.instance, panier = PanierManager.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([m, panier, CatalogueManager.instance]),
      builder: (context, _) {
        final a = _adresse, p = _paiement;
        final pret = a != null && p != null && panier.commandable;
        return PopScope(
          canPop: !_envoi,
          child: Scaffold(
            appBar: barreTitre(context, 'Finaliser la commande'),
            body: AbsorbPointer(
              absorbing: _envoi,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                          Dim.marge, 8, Dim.marge, 28),
                      children: [
                        const BandeauDemo(),
                        _titre(1, 'Lieu de réception'),
                        ..._adresses(m, a),
                        _titre(2, 'Paiement'),
                        for (final x
                            in CatalogueManager.instance.catalogue?.paiements ??
                                const <MoyenPaiement>[])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _Choix(
                              icone: AppIcone.nommee(x.icone,
                                  defaut: AppIcone.billet),
                              actif: x.id == p?.id,
                              onTap: () => setState(() => _paiementId = x.id),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(x.nom, style: AppTextes.sousTitre),
                                    const SizedBox(height: 2),
                                    Text(x.description,
                                        style: AppTextes.secondaire),
                                  ]),
                            ),
                          ),
                        const SizedBox(height: 14),
                        ChampTexte(
                            label: 'Message pour le livreur (facultatif)',
                            hint: 'Sonner deux fois, appeler en arrivant…',
                            controller: _note,
                            lignes: 3,
                            longueurMax: 200,
                            majuscules: TextCapitalization.sentences),
                        _titre(3, 'Récapitulatif'),
                        Carte(
                          child: Column(children: [
                            for (final l in panier.lignes)
                              LigneArticle(
                                  nom: l.produit.nom,
                                  detail:
                                      '${l.format.nom} · ${l.format.volume}',
                                  quantite: l.quantite,
                                  total: l.total,
                                  visuel: l.produit.visuel,
                                  image: l.produit.image),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        const RecapMontants(),
                      ]),
                ),
              ),
            ),
            bottomNavigationBar: BarreBasse(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (a == null && m.adressesChargees)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('Ajoutez une adresse pour continuer.',
                          style: AppTextes.secondaire
                              .copyWith(color: AppColors.attente))),
                BoutonPrincipal('Confirmer',
                    suffixe: fcfa(panier.totalPrix),
                    chargement: _envoi,
                    onPressed: pret ? () => _confirmer(a, p) : null),
              ]),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _adresses(UtilisateurManager m, Adresse? choisie) {
    if (!m.adressesChargees && m.erreurAdresses != null) {
      return [
        Carte(
          child: Row(children: [
            Expanded(
                child: Text(m.erreurAdresses!.message,
                    style: AppTextes.secondaire)),
            TextButton(
                onPressed: m.chargerAdresses, child: const Text('Réessayer')),
          ]),
        ),
      ];
    }
    if (!m.adressesChargees) return const [Squelette(hauteur: 88)];
    return [
      for (final a in m.adresses)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Choix(
              icone: iconeAdresse(a.type),
              actif: a.id == choisie?.id,
              onTap: () => setState(() => _adresseId = a.id),
              child: ResumeAdresse(a)),
        ),
      BoutonSecondaire('Ajouter une adresse',
          icone: AppIcone.plus, onPressed: _ajouterAdresse),
    ];
  }

  Widget _titre(int n, String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColors.rouge, shape: BoxShape.circle),
            child: Text('$n',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.blanc)),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Semantics(
                  header: true, child: Text(t, style: AppTextes.titre))),
        ]),
      );
}

class _Choix extends StatelessWidget {
  final AppIcone icone;
  final bool actif;
  final VoidCallback onTap;
  final Widget child;
  const _Choix(
      {required this.icone,
      required this.actif,
      required this.onTap,
      required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        inMutuallyExclusiveGroup: true,
        checked: actif,
        child: Carte(
          onTap: onTap,
          couleur: actif ? AppColors.rougeFond : AppColors.surface,
          bordure: actif ? AppColors.rougeVif : AppColors.bordure,
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            PastilleIcone(icone,
                fond: actif ? const Color(0xFF451515) : AppColors.surfaceHaute,
                couleur: actif ? AppColors.rougeVif : AppColors.blanc),
            const SizedBox(width: 14),
            Expanded(child: child),
            const SizedBox(width: 10),
            PointChoix(actif),
          ]),
        ),
      );
}

/// Article en lecture seule : validation, suivi.
class LigneArticle extends StatelessWidget {
  final String nom;
  final String detail;
  final int quantite;
  final int total;
  final String visuel;
  final String? image;
  const LigneArticle(
      {super.key,
      required this.nom,
      required this.detail,
      required this.quantite,
      required this.total,
      required this.visuel,
      required this.image});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
              width: 48,
              height: 48,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Vitrine(
                      visuel: visuel,
                      image: image,
                      marge: const EdgeInsets.all(3)))),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$quantite × $nom',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.corps.copyWith(fontWeight: FontWeight.w700)),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.legende),
            ]),
          ),
          const SizedBox(width: 8),
          Text(fcfa(total),
              style: AppTextes.corps.copyWith(fontWeight: FontWeight.w700)),
        ]),
      );
}
