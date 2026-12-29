import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/catalogue_manager.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/choix_photo.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';

/// Saisie d'un format ; chaque ligne garde ses propres champs.
class _SaisieFormat {
  final String id;
  final TextEditingController nom, volume, prix, unites;
  bool disponible;

  _SaisieFormat(FormatProduit? f)
      : id = f?.id ?? '',
        nom = TextEditingController(text: f?.nom),
        volume = TextEditingController(text: f?.volume),
        prix = TextEditingController(text: f == null ? '' : '${f.prix}'),
        unites = TextEditingController(text: '${f?.unites ?? 1}'),
        disponible = f?.disponible ?? true;

  FormatProduit get valeur => FormatProduit(
      id: id,
      nom: nom.text.trim(),
      volume: volume.text.trim(),
      prix: int.tryParse(prix.text) ?? 0,
      unites: int.tryParse(unites.text) ?? 0,
      disponible: disponible);

  void dispose() {
    for (final c in [nom, volume, prix, unites]) {
      c.dispose();
    }
  }
}

/// Création et modification d'un produit ou d'un pack.
class EditionProduitScreen extends StatefulWidget {
  final Produit? produit;
  const EditionProduitScreen({super.key, this.produit});

  /// Illustrations fournies avec l'application, utilisées sans photo.
  static const visuels = [
    'espresso',
    'cappuccino',
    'latte',
    'mocha',
    'americain',
    'macchiato',
    'iced_latte',
    'cold_brew',
    'gobelet',
    'croissant',
    'cookie',
    'pack_matin',
    'duo_frozen',
  ];

  @override
  State<EditionProduitScreen> createState() => _EditionProduitScreenState();
}

class _EditionProduitScreenState extends State<EditionProduitScreen> {
  final _form = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.produit?.nom);
  late final _marque =
      TextEditingController(text: widget.produit?.marque ?? 'Barista');
  late final _description =
      TextEditingController(text: widget.produit?.description);
  late final _notes =
      TextEditingController(text: widget.produit?.notes.join(', '));

  late String _id = widget.produit?.id ?? '';
  late String _categorie = widget.produit?.categorie ??
      CatalogueManager.instance.categories.firstOrNull?.id ??
      '';
  late String _visuel = widget.produit?.visuel ?? 'espresso';
  late final String? _image = widget.produit?.image;
  late int _remise = widget.produit?.remise ?? 0;
  late bool _nouveau = widget.produit?.nouveau ?? true;
  late bool _disponible = widget.produit?.disponible ?? true;
  late final List<_SaisieFormat> _formats = [
    for (final f in widget.produit?.formats ?? const <FormatProduit>[])
      _SaisieFormat(f),
    if (widget.produit == null) _SaisieFormat(null),
  ];
  late List<ArticlePack> _contenu = [...?widget.produit?.contenu];

  /// Photo choisie, pas encore envoyée.
  Uint8List? _photo;
  bool _retirerPhoto = false;
  bool _envoi = false;
  late final String _depart = _empreinte();

  @override
  void initState() {
    super.initState();
    _depart; // figé avant toute saisie
  }

  @override
  void dispose() {
    for (final c in [_nom, _marque, _description, _notes]) {
      c.dispose();
    }
    for (final f in _formats) {
      f.dispose();
    }
    super.dispose();
  }

  Produit get _valeur => Produit(
        id: _id,
        nom: _nom.text.trim(),
        marque: _marque.text.trim(),
        categorie: _categorie,
        description: _description.text.trim(),
        notes: _notes.text
            .split(',')
            .map((n) => n.trim())
            .where((n) => n.isNotEmpty)
            .toList(),
        visuel: _visuel,
        nouveau: _nouveau,
        remise: _remise,
        disponible: _disponible,
        formats: [for (final f in _formats) f.valeur],
        contenu: _contenu,
      );

  String _empreinte() => '${_valeur.toJson()}';
  bool get _modifie =>
      _photo != null || _retirerPhoto || _empreinte() != _depart;

  Future<void> _choisirPhoto() async {
    final o = await choisirPhoto(context,
        retirer: _photo == null && (_image == null || _retirerPhoto)
            ? null
            : () => setState(() {
                  _photo = null;
                  _retirerPhoto = _image != null;
                }));
    if (o == null || !mounted) return;
    setState(() {
      _photo = o;
      _retirerPhoto = false;
    });
  }

  Future<void> _enregistrer() async {
    if (_envoi) return;
    if (!_form.currentState!.validate()) {
      return afficherMessage(context, 'Vérifiez les champs en rouge.',
          icone: AppIcone.alerte, couleur: AppColors.rougeVif);
    }
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    final m = CatalogueManager.instance;
    try {
      final p = await m.enregistrer(_valeur);
      // Créé même si la photo échoue ensuite : un nouvel essai le modifie.
      _id = p.id;
      if (_photo != null) await m.envoyerPhoto(p.id, _photo!);
      if (_retirerPhoto) await m.supprimerPhoto(p.id);
      if (!mounted) return;
      final messager = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messager
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('« ${p.nom} » enregistré')));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(context,
        titre: 'Supprimer ce produit ?',
        texte:
            '« ${widget.produit!.nom} » disparaîtra définitivement du catalogue. Les commandes passées sont conservées. Pour une rupture passagère, rendez-le plutôt indisponible.',
        action: 'Supprimer')) return;
    if (!mounted) return;
    setState(() => _envoi = true);
    try {
      await CatalogueManager.instance.supprimer(_id);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  Future<void> _ajouterArticle() async {
    FocusScope.of(context).unfocus();
    final choisis = {for (final a in _contenu) a.formatId};
    final a = await showModalBottomSheet<ArticlePack>(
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
            const Text('Ajouter au pack', style: AppTextes.titre),
            const SizedBox(height: 8),
            for (final p in CatalogueManager.instance.produits)
              if (!p.estPack && p.id != _id)
                for (final f in p.formats)
                  if (!choisis.contains(f.id))
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(p.nom, style: AppTextes.sousTitre),
                        subtitle: Text('${f.nom} · ${f.volume}',
                            style: AppTextes.secondaire),
                        trailing: Text(fcfa(f.prix), style: AppTextes.corps),
                        onTap: () => Navigator.pop(
                            context,
                            ArticlePack(
                                formatId: f.id,
                                nom: '${p.nom} ${f.volume}',
                                quantite: 1))),
          ],
        ),
      ),
    );
    if (a != null && mounted) setState(() => _contenu = [..._contenu, a]);
  }

  static String? _requis(String v) => v.isEmpty ? 'À remplir' : null;

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (sorti, _) async {
        if (sorti || _envoi) return;
        if (!_modifie ||
            await confirmer(context,
                titre: 'Quitter sans enregistrer ?',
                texte: 'Vos modifications seront perdues.',
                action: 'Quitter')) {
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: barreTitre(context,
            widget.produit == null ? 'Nouveau produit' : 'Modifier le produit',
            actions: [
              if (widget.produit != null)
                Center(
                    child: BoutonIcone(AppIcone.corbeille,
                        label: 'Supprimer le produit',
                        onPressed: _envoi ? null : _supprimer)),
            ]),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
            child: Colonne(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _photoProduit(),
                    const SizedBox(height: 22),
                    ChampTexte(
                        label: 'Nom',
                        hint: 'Ex : Cappuccino',
                        controller: _nom,
                        longueurMax: 80,
                        majuscules: TextCapitalization.words,
                        validateur: _requis),
                    ChampTexte(
                        label: 'Marque',
                        hint: 'Barista',
                        controller: _marque,
                        longueurMax: 60,
                        majuscules: TextCapitalization.words,
                        validateur: _requis),
                    const _Libelle('Catégorie'),
                    Wrap(spacing: 8, runSpacing: 2, children: [
                      for (final c in cat.categories)
                        Puce(c.nom,
                            icone: AppIcone.nommee(c.icone),
                            active: c.id == _categorie,
                            onTap: () => setState(() => _categorie = c.id)),
                    ]),
                    const SizedBox(height: 18),
                    ChampTexte(
                        label: 'Description',
                        hint: 'Une ou deux phrases qui donnent envie',
                        controller: _description,
                        lignes: 4,
                        longueurMax: 500,
                        majuscules: TextCapitalization.sentences),
                    ChampTexte(
                        label: 'Notes de goût (6 maximum)',
                        hint: 'Séparées par des virgules : Doux, Cacao',
                        controller: _notes,
                        longueurMax: 200,
                        action: TextInputAction.done,
                        validateur: (v) {
                          final n = v
                              .split(',')
                              .map((x) => x.trim())
                              .where((x) => x.isNotEmpty);
                          return n.length > 6 || n.any((x) => x.length > 40)
                              ? '6 notes au maximum, 40 caractères chacune'
                              : null;
                        }),
                    TitreSection('Formats et prix',
                        sousTitre: 'Prix hors remise, en FCFA',
                        action: 'Ajouter',
                        onAction: _formats.length >= 12
                            ? null
                            : () => setState(
                                () => _formats.add(_SaisieFormat(null))),
                        padding: const EdgeInsets.fromLTRB(0, 10, 0, 12)),
                    for (final (i, f) in _formats.indexed) _format(i, f),
                    TitreSection('Contenu du pack',
                        sousTitre: 'Laissez vide si ce n\'est pas un pack',
                        action: 'Ajouter',
                        onAction:
                            _contenu.length >= 12 ? null : _ajouterArticle,
                        padding: const EdgeInsets.fromLTRB(0, 10, 0, 12)),
                    for (final a in _contenu)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(children: [
                          Expanded(
                              child: Text(a.nom, style: AppTextes.sousTitre)),
                          const SizedBox(width: 10),
                          SelecteurQuantite(
                              quantite: a.quantite,
                              min: 0,
                              onChange: (q) => setState(() => _contenu = [
                                    for (final x in _contenu)
                                      if (x != a)
                                        x
                                      else if (q > 0)
                                        ArticlePack(
                                            formatId: a.formatId,
                                            nom: a.nom,
                                            quantite: q)
                                  ])),
                        ]),
                      ),
                    const TitreSection('Mise en avant',
                        padding: EdgeInsets.fromLTRB(0, 16, 0, 12)),
                    Carte(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LigneInterrupteur(
                                titre: 'Disponible à la vente',
                                detail: 'Sinon affiché comme épuisé',
                                valeur: _disponible,
                                onChange: (v) =>
                                    setState(() => _disponible = v)),
                            LigneInterrupteur(
                                titre: 'Nouveauté',
                                detail: 'Badge « Nouveau » et section dédiée',
                                valeur: _nouveau,
                                onChange: (v) => setState(() => _nouveau = v)),
                            const SizedBox(height: 10),
                            Row(children: [
                              const Expanded(
                                  child: Text('Remise',
                                      style: AppTextes.sousTitre)),
                              Text(_remise == 0 ? 'Aucune' : '-$_remise %',
                                  style: AppTextes.sousTitre.copyWith(
                                      color: _remise == 0
                                          ? AppColors.grisTexte
                                          : AppColors.rougeVif)),
                            ]),
                            Slider(
                                value: _remise.toDouble(),
                                max: 90,
                                divisions: 18,
                                label: '$_remise %',
                                activeColor: AppColors.rouge,
                                inactiveColor: AppColors.bordure,
                                onChanged: (v) =>
                                    setState(() => _remise = v.round())),
                            const Text(
                                'Ne se cumule pas avec le Happy Hour : la plus forte des deux s\'applique.',
                                style: AppTextes.legende),
                          ]),
                    ),
                  ]),
            ),
          ),
        ),
        bottomNavigationBar: BarreBasse(
            child: BoutonPrincipal('Enregistrer',
                chargement: _envoi, onPressed: _enregistrer)),
      ),
    );
  }

  Widget _photoProduit() {
    final image = _retirerPhoto ? null : _image;
    final sansPhoto = _photo == null && image == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(
        button: true,
        label: sansPhoto ? 'Ajouter une photo' : 'Changer la photo',
        excludeSemantics: true,
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Dim.rayon),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _envoi ? null : _choisirPhoto,
            child: SizedBox(
              height: 210,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                if (_photo != null)
                  Image.memory(_photo!, fit: BoxFit.contain, cacheHeight: 700)
                else
                  Vitrine(
                      visuel: _visuel,
                      image: image,
                      marge: const EdgeInsets.all(18)),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Etiquette(
                      sansPhoto ? 'Ajouter une photo' : 'Changer la photo',
                      icone: AppIcone.photo,
                      fond: const Color(0xCC1F1F1F)),
                ),
              ]),
            ),
          ),
        ),
      ),
      if (sansPhoto) ...[
        const SizedBox(height: 14),
        const _Libelle('Illustration, tant qu\'il n\'y a pas de photo'),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: EditionProduitScreen.visuels.length,
            separatorBuilder: (context, i) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final v = EditionProduitScreen.visuels[i];
              return Semantics(
                button: true,
                selected: v == _visuel,
                label: 'Illustration ${v.replaceAll('_', ' ')}',
                child: GestureDetector(
                  onTap: () => setState(() => _visuel = v),
                  child: Container(
                    width: 64,
                    clipBehavior: Clip.antiAlias,
                    foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            width: v == _visuel ? 2 : 1,
                            color: v == _visuel
                                ? AppColors.rougeVif
                                : AppColors.bordure)),
                    decoration:
                        BoxDecoration(borderRadius: BorderRadius.circular(14)),
                    child: Vitrine(visuel: v, marge: const EdgeInsets.all(6)),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ]);
  }

  Widget _format(int i, _SaisieFormat f) {
    String? entier(String v, int max) {
      final n = int.tryParse(v);
      return n == null || n < 1 || n > max ? 'Invalide' : null;
    }

    return Padding(
      key: ObjectKey(f),
      padding: const EdgeInsets.only(bottom: 12),
      child: Carte(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: ChampTexte(
                    label: 'Nom du format',
                    hint: 'Moyen',
                    controller: f.nom,
                    longueurMax: 60,
                    majuscules: TextCapitalization.sentences,
                    validateur: _requis)),
            const SizedBox(width: 12),
            Expanded(
                child: ChampTexte(
                    label: 'Contenance',
                    hint: '25 cl',
                    controller: f.volume,
                    longueurMax: 40,
                    validateur: _requis)),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: ChampTexte(
                    label: 'Prix (FCFA)',
                    hint: '3800',
                    controller: f.prix,
                    clavier: TextInputType.number,
                    longueurMax: 8,
                    formats: [FilteringTextInputFormatter.digitsOnly],
                    validateur: (v) => entier(v, 10000000))),
            const SizedBox(width: 12),
            Expanded(
                child: ChampTexte(
                    label: 'Unités par lot',
                    hint: '1',
                    controller: f.unites,
                    clavier: TextInputType.number,
                    longueurMax: 3,
                    formats: [FilteringTextInputFormatter.digitsOnly],
                    validateur: (v) => entier(v, 999))),
          ]),
          Row(children: [
            Expanded(
                child: LigneInterrupteur(
                    titre: 'Disponible',
                    valeur: f.disponible,
                    onChange: (v) => setState(() => f.disponible = v))),
            if (_formats.length > 1) ...[
              const SizedBox(width: 8),
              BoutonIcone(AppIcone.corbeille,
                  label: 'Retirer ce format',
                  fond: AppColors.surfaceHaute,
                  couleur: AppColors.rougeVif, onPressed: () {
                setState(() => _formats.removeAt(i));
                // Libéré une fois ses champs retirés de l'écran.
                WidgetsBinding.instance
                    .addPostFrameCallback((_) => f.dispose());
              }),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _Libelle extends StatelessWidget {
  final String texte;
  const _Libelle(this.texte);

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(texte,
          style: AppTextes.corps
              .copyWith(fontSize: 13, fontWeight: FontWeight.w700)));
}
