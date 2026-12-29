import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/catalogue_manager.dart';
import '../models/banniere.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/apercu_banniere.dart';
import '../widgets/choix_photo.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';

/// Image, textes et lien d'une bannière, avec l'aperçu en direct.
/// Renvoie `true` si quelque chose a été enregistré.
class EditionBanniereScreen extends StatefulWidget {
  final Banniere? banniere;
  final Reglages reglages;
  const EditionBanniereScreen(
      {super.key, this.banniere, required this.reglages});

  @override
  State<EditionBanniereScreen> createState() => _EditionBanniereScreenState();
}

class _EditionBanniereScreenState extends State<EditionBanniereScreen> {
  final _form = GlobalKey<FormState>();
  late final _surTitre = TextEditingController(text: widget.banniere?.surTitre);
  late final _titre = TextEditingController(text: widget.banniere?.titre);
  late final _badge = TextEditingController(text: widget.banniere?.badge);
  late final _bouton = TextEditingController(text: widget.banniere?.bouton);
  late String _id = widget.banniere?.id ?? '';
  late LienBanniere _lien = widget.banniere?.lien ?? LienBanniere.catalogue;
  late String _lienId = widget.banniere?.lienId ?? '';
  late bool _active = widget.banniere?.active ?? true;
  Uint8List? _photo;
  bool _envoi = false;

  /// Une partie est déjà enregistrée : la liste doit être relue en sortant.
  bool _change = false;
  late final String _depart;

  @override
  void initState() {
    super.initState();
    _depart = _empreinte();
  }

  @override
  void dispose() {
    for (final c in [_surTitre, _titre, _badge, _bouton]) {
      c.dispose();
    }
    super.dispose();
  }

  Banniere get _valeur => Banniere(
      id: _id,
      image: widget.banniere?.image,
      surTitre: _surTitre.text.trim(),
      titre: _titre.text.trim(),
      badge: _badge.text.trim(),
      bouton: _bouton.text.trim(),
      lien: _lien,
      lienId: _lienId,
      active: _active);

  String _empreinte() => '${_valeur.toJson()}';
  bool get _modifie => _photo != null || _empreinte() != _depart;

  bool get _viseUnElement =>
      _lien == LienBanniere.produit || _lien == LienBanniere.categorie;

  Future<void> _choisirImage() async {
    final o = await choisirPhoto(context, cote: 1600);
    if (o != null && mounted) setState(() => _photo = o);
  }

  void _refuser(String message) => afficherMessage(context, message,
      icone: AppIcone.alerte, couleur: AppColors.rougeVif);

  Future<void> _enregistrer() async {
    if (_envoi) return;
    if (!_form.currentState!.validate()) {
      return _refuser('Donnez un titre à la bannière.');
    }
    if (_photo == null && widget.banniere?.image == null) {
      return _refuser('Ajoutez une image à la bannière.');
    }
    if (_viseUnElement && _lienId.isEmpty) {
      return _refuser(_lien == LienBanniere.produit
          ? 'Choisissez le produit à ouvrir.'
          : 'Choisissez la catégorie à ouvrir.');
    }
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      final b = await AdminApi.instance.enregistrerBanniere(_valeur);
      // Créée même si l'image échoue ensuite : un nouvel essai la complète.
      _id = b.id;
      _change = true;
      if (_photo != null) {
        await AdminApi.instance.envoyerImageBanniere(b.id, _photo!);
      }
      if (!mounted) return;
      afficherMessage(context, 'Bannière enregistrée',
          icone: AppIcone.coche, couleur: AppColors.succes);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(context,
        titre: 'Supprimer cette bannière ?',
        texte:
            'Son image et ses textes seront perdus. Pour la retirer un moment, masquez-la plutôt.',
        action: 'Supprimer')) return;
    if (!mounted) return;
    setState(() => _envoi = true);
    try {
      await AdminApi.instance.supprimerBanniere(_id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  Future<void> _choisirProduit() async {
    FocusScope.of(context).unfocus();
    final p = await showModalBottomSheet<Produit>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge,
              20 + MediaQuery.paddingOf(context).bottom),
          children: [
            const Text('Choisir un produit', style: AppTextes.titre),
            const SizedBox(height: 8),
            for (final p in CatalogueManager.instance.produits)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _Vignette(p),
                  title: Text(p.nom, style: AppTextes.sousTitre),
                  subtitle: Text(
                      p.disponible
                          ? fcfa(p.prixAffiche)
                          : '${fcfa(p.prixAffiche)} · épuisé',
                      style: AppTextes.secondaire),
                  trailing: p.id == _lienId
                      ? const Icone(AppIcone.coche,
                          taille: 20, couleur: AppColors.rougeVif)
                      : null,
                  onTap: () => Navigator.pop(context, p)),
          ],
        ),
      ),
    );
    if (p != null && mounted) setState(() => _lienId = p.id);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (sorti, _) async {
          if (sorti || _envoi) return;
          if (!_modifie ||
              await confirmer(context,
                  titre: 'Quitter sans enregistrer ?',
                  texte: 'Vos modifications seront perdues.',
                  action: 'Quitter')) {
            if (context.mounted) Navigator.of(context).pop(_change);
          }
        },
        child: Scaffold(
          appBar: barreTitre(
              context,
              widget.banniere == null
                  ? 'Nouvelle bannière'
                  : 'Modifier la bannière',
              actions: [
                if (widget.banniere != null)
                  Center(
                      child: BoutonIcone(AppIcone.corbeille,
                          label: 'Supprimer la bannière',
                          onPressed: _envoi ? null : _supprimer)),
              ]),
          body: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
              child: Colonne(child: _contenu()),
            ),
          ),
          bottomNavigationBar: BarreBasse(
              child: BoutonPrincipal('Enregistrer',
                  chargement: _envoi, onPressed: _enregistrer)),
        ),
      );

  Widget _contenu() {
    final happy = _lien == LienBanniere.happyHour;
    final r = widget.reglages;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListenableBuilder(
        listenable: Listenable.merge([_surTitre, _titre, _badge, _bouton]),
        builder: (context, _) => ApercuBanniere(
            banniere: _valeur,
            reglages: r,
            nouvelleImage: _photo == null ? null : MemoryImage(_photo!)),
      ),
      const SizedBox(height: 14),
      BoutonSecondaire(
          _photo == null && widget.banniere?.image == null
              ? 'Ajouter une image'
              : 'Changer l\'image',
          icone: AppIcone.photo,
          onPressed: _envoi ? null : _choisirImage),
      const SizedBox(height: 8),
      const Text(
          'Une photo en largeur rend mieux : les bords qui dépassent sont coupés, comme dans l\'aperçu.',
          style: AppTextes.legende),
      const SizedBox(height: 22),
      ChampTexte(
          label: 'Titre',
          hint: 'Ex : Nouveau : Mocha',
          controller: _titre,
          longueurMax: 60,
          majuscules: TextCapitalization.sentences,
          validateur: (v) => v.isEmpty ? 'À remplir' : null),
      ChampTexte(
          label: 'Texte au-dessus du titre',
          hint: happy
              ? 'Vide : les horaires du Happy Hour'
              : 'Ex : Chocolat noir intense',
          controller: _surTitre,
          longueurMax: 60,
          majuscules: TextCapitalization.sentences),
      ChampTexte(
          label: 'Étiquette rouge',
          hint: happy
              ? 'Vide : la remise du Happy Hour'
              : _lien == LienBanniere.produit
                  ? 'Vide : le prix du produit'
                  : 'Vide : pas d\'étiquette',
          controller: _badge,
          longueurMax: 20,
          majuscules: TextCapitalization.sentences),
      ChampTexte(
          label: 'Texte du bouton',
          hint: happy ? 'Vide : adapté à l\'heure' : 'Vide : Découvrir',
          controller: _bouton,
          longueurMax: 24,
          majuscules: TextCapitalization.sentences,
          action: TextInputAction.done),
      const TitreSection('Au toucher, ouvrir',
          padding: EdgeInsets.fromLTRB(0, 6, 0, 10)),
      Wrap(spacing: 8, runSpacing: 2, children: [
        for (final l in LienBanniere.values)
          Puce(l.libelle,
              active: l == _lien,
              onTap: () => setState(() {
                    if (l != _lien) _lienId = '';
                    _lien = l;
                  })),
      ]),
      if (_viseUnElement) ...[
        const SizedBox(height: 12),
        ListenableBuilder(
            listenable: CatalogueManager.instance,
            builder: (context, _) =>
                _lien == LienBanniere.produit ? _produit() : _categories()),
      ],
      if (happy)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
              r.happyActif
                  ? 'La bannière suit le Happy Hour : elle disparaît si vous le coupez.'
                  : 'Le Happy Hour est coupé : la bannière reviendra quand vous l\'activerez.',
              style: AppTextes.secondaire),
        ),
      const SizedBox(height: 20),
      Carte(
        child: LigneInterrupteur(
            titre: 'Visible par les clients',
            detail: 'Sinon gardée ici, sans être affichée',
            valeur: _active,
            onChange: (v) => setState(() => _active = v)),
      ),
    ]);
  }

  Widget _produit() {
    final p = CatalogueManager.instance.trouver(_lienId);
    return Carte(
      onTap: _choisirProduit,
      child: Row(children: [
        if (p == null) const PastilleIcone(AppIcone.boisson) else _Vignette(p),
        const SizedBox(width: 14),
        Expanded(
            child: Text(p?.nom ?? 'Choisir un produit',
                style: AppTextes.sousTitre)),
        const Icone(AppIcone.chevronDroite,
            taille: 18, couleur: AppColors.grisTexte),
      ]),
    );
  }

  Widget _categories() => Wrap(spacing: 8, runSpacing: 2, children: [
        for (final c in CatalogueManager.instance.categories)
          Puce(c.nom,
              icone: AppIcone.nommee(c.icone),
              active: c.id == _lienId,
              onTap: () => setState(() => _lienId = c.id)),
      ]);
}

class _Vignette extends StatelessWidget {
  final Produit produit;
  const _Vignette(this.produit);

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: 46,
      child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Vitrine(
              visuel: produit.visuel,
              image: produit.image,
              marge: const EdgeInsets.all(4))));
}
