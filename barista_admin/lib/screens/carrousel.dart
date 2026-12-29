import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../models/banniere.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/apercu_banniere.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'edition_banniere.dart';

/// Bannières de l'accueil client : ordre, visibilité, ajout.
class CarrouselScreen extends StatefulWidget {
  const CarrouselScreen({super.key});

  @override
  State<CarrouselScreen> createState() => _CarrouselScreenState();
}

class _CarrouselScreenState extends State<CarrouselScreen> {
  static const _max = 10;
  List<Banniere>? _bannieres;
  Reglages? _reglages;
  ApiException? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final api = AdminApi.instance;
      final envoi = (api.bannieres(), api.reglages());
      await Future.wait([envoi.$1, envoi.$2]);
      final b = await envoi.$1, r = await envoi.$2;
      if (!mounted) return;
      setState(() {
        _bannieres = b;
        _reglages = r;
        _erreur = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e);
      if (_bannieres != null) afficherErreur(context, e);
    }
  }

  Future<void> _ouvrir([Banniere? b]) async {
    if (b == null && _bannieres!.length >= _max) {
      return afficherMessage(context,
          'Le carrousel est limité à $_max bannières. Supprimez-en une d\'abord.');
    }
    final change = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) =>
            EditionBanniereScreen(banniere: b, reglages: _reglages!)));
    if (change == true && mounted) _charger();
  }

  Future<void> _deplacer(int de, int vers) async {
    final avant = _bannieres!;
    if (vers > de) vers--;
    if (de == vers) return;
    final l = [...avant];
    l.insert(vers, l.removeAt(de));
    setState(() => _bannieres = l);
    try {
      final r =
          await AdminApi.instance.ordonnerBannieres([for (final b in l) b.id]);
      if (mounted) setState(() => _bannieres = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _bannieres = avant);
      afficherErreur(context, e);
      _charger();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _bannieres;
    return Scaffold(
      appBar: barreTitre(context, 'Carrousel d\'accueil', actions: [
        Center(
            child: BoutonIcone(AppIcone.plus,
                label: 'Ajouter une bannière',
                fond: AppColors.rouge,
                onPressed: l == null ? null : _ouvrir)),
      ]),
      body: l == null
          ? (_erreur == null
              ? const ListeSquelette(hauteur: 240)
              : EtatErreur(
                  erreur: _erreur!,
                  onReessayer: () {
                    setState(() => _erreur = null);
                    _charger();
                  }))
          : Colonne(
              child: RefreshIndicator(
                onRefresh: _charger,
                color: AppColors.rougeVif,
                backgroundColor: AppColors.surfaceHaute,
                child: l.isEmpty
                    ? PleinEcran(
                        child: EtatVide(
                            icone: AppIcone.photo,
                            titre: 'Carrousel vide',
                            texte:
                                'L\'accueil des clients s\'affiche sans carrousel.',
                            action: 'Ajouter une bannière',
                            onAction: _ouvrir))
                    // Les produits servent aux prix et aux alertes des cartes.
                    : ListenableBuilder(
                        listenable: CatalogueManager.instance,
                        builder: (context, _) => _liste(l)),
              ),
            ),
    );
  }

  Widget _liste(List<Banniere> l) => ReorderableListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
        buildDefaultDragHandles: false,
        proxyDecorator: (child, i, animation) =>
            Material(type: MaterialType.transparency, child: child),
        header: const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text(
              'Touchez une bannière pour changer son image et ses textes. Glissez la poignée pour changer l\'ordre.',
              style: AppTextes.secondaire),
        ),
        itemCount: l.length,
        onReorder: _deplacer,
        itemBuilder: (context, i) => Padding(
          key: ValueKey(l[i].id),
          padding: const EdgeInsets.only(bottom: 14),
          child: _Ligne(
              banniere: l[i],
              reglages: _reglages!,
              rang: i,
              onTap: () => _ouvrir(l[i])),
        ),
      );
}

class _Ligne extends StatelessWidget {
  final Banniere banniere;
  final Reglages reglages;
  final int rang;
  final VoidCallback onTap;
  const _Ligne(
      {required this.banniere,
      required this.reglages,
      required this.rang,
      required this.onTap});

  /// Pourquoi les clients ne voient pas la bannière, ou `null`.
  String? get _absence {
    if (!banniere.active) return 'Masquée';
    if (banniere.image == null) return 'Image manquante';
    if (banniere.lien == LienBanniere.happyHour && !reglages.happyActif) {
      return 'Happy Hour coupé';
    }
    return null;
  }

  String get _destination {
    final cat = CatalogueManager.instance;
    return switch (banniere.lien) {
      LienBanniere.produit =>
        'Ouvre : ${cat.trouver(banniere.lienId)?.nom ?? 'un produit'}',
      LienBanniere.categorie => 'Ouvre : ${cat.nomCategorie(banniere.lienId)}',
      LienBanniere.offres => 'Ouvre les offres',
      LienBanniere.catalogue => 'Ouvre le catalogue',
      LienBanniere.happyHour => 'Ouvre les boissons',
    };
  }

  @override
  Widget build(BuildContext context) {
    final absence = _absence;
    return Carte(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(children: [
        Opacity(
            opacity: absence == null ? 1 : .45,
            child: ApercuBanniere(banniere: banniere, reglages: reglages)),
        const SizedBox(height: 6),
        Row(children: [
          const SizedBox(width: 6),
          Expanded(
              child: Text(_destination,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.secondaire)),
          const SizedBox(width: 8),
          absence == null
              ? const Etiquette('Visible',
                  couleur: AppColors.succes, fond: AppColors.succesFond)
              : Etiquette(absence,
                  couleur: AppColors.attente, fond: AppColors.attenteFond),
          ReorderableDragStartListener(
            index: rang,
            child: Semantics(
              label: 'Déplacer « ${banniere.titre} »',
              child: const SizedBox.square(
                  dimension: 48,
                  child: Center(
                      child: Icon(Icons.drag_handle_rounded,
                          color: AppColors.grisTexte))),
            ),
          ),
        ]),
      ]),
    );
  }
}
