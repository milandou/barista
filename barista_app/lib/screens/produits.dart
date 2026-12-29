import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../models/produit.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'recherche.dart';

enum TriProduits {
  pertinence('Les plus demandés'),
  prixCroissant('Prix croissant'),
  prixDecroissant('Prix décroissant'),
  nom('Nom, de A à Z');

  final String libelle;
  const TriProduits(this.libelle);
}

class FiltresProduits {
  final String? categorie;
  final Set<String> marques;
  final Set<TailleFormat> tailles;
  final RangeValues? prix;
  final bool disponibles;
  final bool offresSeules;
  final TriProduits tri;

  const FiltresProduits({
    this.categorie,
    this.marques = const {},
    this.tailles = const {},
    this.prix,
    this.disponibles = false,
    this.offresSeules = false,
    this.tri = TriProduits.pertinence,
  });

  FiltresProduits copie({
    String? Function()? categorie,
    Set<String>? marques,
    Set<TailleFormat>? tailles,
    RangeValues? Function()? prix,
    bool? disponibles,
    bool? offresSeules,
    TriProduits? tri,
  }) =>
      FiltresProduits(
        categorie: categorie == null ? this.categorie : categorie(),
        marques: marques ?? this.marques,
        tailles: tailles ?? this.tailles,
        prix: prix == null ? this.prix : prix(),
        disponibles: disponibles ?? this.disponibles,
        offresSeules: offresSeules ?? this.offresSeules,
        tri: tri ?? this.tri,
      );

  /// Nombre de critères actifs, hors catégorie et tri déjà visibles.
  int get actifs =>
      marques.length +
      tailles.length +
      (prix == null ? 0 : 1) +
      (disponibles ? 1 : 0) +
      (offresSeules ? 1 : 0);

  /// Un produit est retenu si un même format remplit prix, taille et stock.
  List<Produit> appliquer(List<Produit> produits) {
    final cat = CatalogueManager.instance;
    bool formatOk(Produit p, FormatProduit f) {
      final v = cat.prixDe(p, f);
      return (tailles.isEmpty || tailles.contains(p.tailleDe(f))) &&
          (prix == null || (v >= prix!.start && v <= prix!.end)) &&
          (!disponibles || p.formatDisponible(f));
    }

    final l = [
      for (final p in produits)
        if ((categorie == null || p.categorie == categorie) &&
            (marques.isEmpty || marques.contains(p.marque)) &&
            (!offresSeules || cat.remiseDe(p) > 0) &&
            p.formats.any((f) => formatOk(p, f)))
          p,
    ];
    int prixAffiche(Produit p) => cat.prixDe(p, p.formatParDefaut);
    switch (tri) {
      case TriProduits.pertinence:
        // Tri stable : à égalité, l'ordre du catalogue est conservé.
        final rang = {for (final (i, p) in l.indexed) p: i};
        l.sort((a, b) => b.commandes != a.commandes
            ? b.commandes.compareTo(a.commandes)
            : rang[a]!.compareTo(rang[b]!));
      case TriProduits.prixCroissant:
        l.sort((a, b) => prixAffiche(a).compareTo(prixAffiche(b)));
      case TriProduits.prixDecroissant:
        l.sort((a, b) => prixAffiche(b).compareTo(prixAffiche(a)));
      case TriProduits.nom:
        l.sort((a, b) => CatalogueManager.normaliser(a.nom)
            .compareTo(CatalogueManager.normaliser(b.nom)));
    }
    return l;
  }
}

class ProduitsScreen extends StatelessWidget {
  const ProduitsScreen({super.key});

  static final ValueNotifier<FiltresProduits> filtres =
      ValueNotifier(const FiltresProduits());

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([cat, filtres]),
        builder: (context, _) {
          if (cat.catalogue == null && cat.erreur != null) {
            return EtatErreur(erreur: cat.erreur!, onReessayer: cat.charger);
          }
          final f = filtres.value;
          final l = f.appliquer(cat.produits);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(Dim.marge, 14, Dim.marge, 10),
                  child: Row(children: [
                    Expanded(
                        child: Semantics(
                            header: true,
                            child: const Text('Produits',
                                style: AppTextes.ecran))),
                    BoutonIcone(AppIcone.recherche,
                        label: 'Rechercher',
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const RechercheScreen()))),
                    const SizedBox(width: 10),
                    BoutonIcone(AppIcone.filtres,
                        label: 'Filtres',
                        pastille: f.actifs,
                        onPressed: cat.catalogue == null
                            ? null
                            : () => _ouvrirFiltres(context)),
                  ]),
                ),
                SizedBox(
                  height: 34 + MediaQuery.textScalerOf(context).scale(14),
                  child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding:
                          const EdgeInsets.symmetric(horizontal: Dim.marge),
                      children: [
                        Puce('Tous',
                            icone: AppIcone.grille,
                            active: f.categorie == null,
                            onTap: () =>
                                filtres.value = f.copie(categorie: () => null)),
                        for (final c in cat.categories)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Puce(c.nom,
                                icone: AppIcone.nommee(c.icone),
                                active: f.categorie == c.id,
                                onTap: () => filtres.value =
                                    f.copie(categorie: () => c.id)),
                          ),
                      ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Dim.marge, 2, 8, 2),
                  child: Row(children: [
                    Expanded(
                        child: Text(
                            cat.catalogue == null
                                ? 'Chargement…'
                                : pluriel(l.length, 'produit'),
                            style: AppTextes.secondaire)),
                    Expanded(
                        flex: 2,
                        child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                                fit: BoxFit.scaleDown, child: _MenuTri(f)))),
                  ]),
                ),
                Expanded(child: _liste(context, cat, l)),
              ]);
        },
      ),
    );
  }

  Widget _liste(BuildContext context, CatalogueManager cat, List<Produit> l) {
    const marge = EdgeInsets.fromLTRB(Dim.marge, 4, Dim.marge, 28);
    if (cat.catalogue == null) {
      return GridView.builder(
          padding: marge,
          gridDelegate: grilleProduits(context),
          itemCount: 6,
          itemBuilder: (context, i) => const Squelette());
    }
    if (l.isEmpty) {
      return EtatVide(
        icone: AppIcone.filtres,
        titre: 'Aucun produit trouvé',
        texte: 'Aucun article ne correspond à tous ces critères.',
        action: 'Effacer les filtres',
        onAction: () => filtres.value = const FiltresProduits(),
      );
    }
    return RefreshIndicator(
      color: AppColors.blanc,
      backgroundColor: AppColors.rouge,
      onRefresh: cat.charger,
      child: GridView.builder(
        key: ValueKey(filtres.value.categorie),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: marge,
        gridDelegate: grilleProduits(context),
        itemCount: l.length,
        itemBuilder: (context, i) => Apparition(
            key: ValueKey(l[i].id),
            rang: i,
            child: CarteProduit(l[i], origine: 'catalogue')),
      ),
    );
  }

  Future<void> _ouvrirFiltres(BuildContext context) async {
    final r = await showModalBottomSheet<FiltresProduits>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _FeuilleFiltres(filtres.value));
    if (r != null) filtres.value = r;
  }
}

class _MenuTri extends StatelessWidget {
  final FiltresProduits f;
  const _MenuTri(this.f);

  @override
  Widget build(BuildContext context) => PopupMenuButton<TriProduits>(
        tooltip: 'Trier',
        color: AppColors.surfaceHaute,
        surfaceTintColor: Colors.transparent,
        initialValue: f.tri,
        onSelected: (t) => ProduitsScreen.filtres.value = f.copie(tri: t),
        itemBuilder: (context) => [
          for (final t in TriProduits.values)
            PopupMenuItem(
                value: t, child: Text(t.libelle, style: AppTextes.corps))
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icone(AppIcone.tri, taille: 17),
              const SizedBox(width: 6),
              Text(f.tri.libelle,
                  style: AppTextes.corps
                      .copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

class _FeuilleFiltres extends StatefulWidget {
  final FiltresProduits initial;
  const _FeuilleFiltres(this.initial);

  @override
  State<_FeuilleFiltres> createState() => _FeuilleFiltresState();
}

class _FeuilleFiltresState extends State<_FeuilleFiltres> {
  late FiltresProduits _f = widget.initial;

  Set<T> _basculer<T>(Set<T> s, T v) =>
      s.contains(v) ? ({...s}..remove(v)) : {...s, v};

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    final marques = {for (final p in cat.produits) p.marque}.toList();
    final tailles = {
      for (final p in cat.produits) ...p.formats.map(p.tailleDe)
    };
    final prix = [
      for (final p in cat.produits) ...p.formats.map((f) => cat.prixDe(p, f))
    ]..sort();
    // Bornes arrondies au millier.
    final min = (prix.first ~/ 1000 * 1000).toDouble(),
        max = ((prix.last + 999) ~/ 1000 * 1000).toDouble();
    final choisi = RangeValues((_f.prix?.start ?? min).clamp(min, max),
        (_f.prix?.end ?? max).clamp(min, max));
    final n = _f.appliquer(cat.produits).length;

    Widget titre(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 6),
        child: Text(t, style: AppTextes.sousTitre));
    Widget bascule(AppIcone i, String t, bool v, ValueChanged<bool> f) =>
        MergeSemantics(
          child: InkWell(
            onTap: () => f(!v),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icone(i, taille: 20, couleur: AppColors.grisTexte),
                const SizedBox(width: 12),
                Expanded(child: Text(t, style: AppTextes.corps)),
                Switch(value: v, onChanged: f),
              ]),
            ),
          ),
        );

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Dim.marge, 0, 8, 0),
        child: Row(children: [
          const Expanded(child: Text('Filtres', style: AppTextes.titre)),
          TextButton(
              onPressed: () => setState(() =>
                  _f = FiltresProduits(categorie: _f.categorie, tri: _f.tri)),
              child: const Text('Réinitialiser')),
        ]),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            titre('Marque'),
            Wrap(spacing: 8, children: [
              for (final m in marques)
                Puce(m,
                    active: _f.marques.contains(m),
                    onTap: () => setState(() =>
                        _f = _f.copie(marques: _basculer(_f.marques, m)))),
            ]),
            titre('Format'),
            Wrap(spacing: 8, children: [
              for (final t in TailleFormat.values)
                if (tailles.contains(t))
                  Puce(t.libelle,
                      active: _f.tailles.contains(t),
                      onTap: () => setState(() =>
                          _f = _f.copie(tailles: _basculer(_f.tailles, t)))),
            ]),
            titre('Prix'),
            Text(
                'De ${fcfa(choisi.start.round())} à ${fcfa(choisi.end.round())}',
                style: AppTextes.secondaire),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                  inactiveTrackColor: AppColors.bordure,
                  thumbColor: AppColors.blanc,
                  overlayColor: const Color(0x33C62828)),
              child: RangeSlider(
                values: choisi,
                min: min,
                max: max,
                divisions: ((max - min) / 500).round(),
                semanticFormatterCallback: (v) => fcfa(v.round()),
                onChanged: (v) => setState(() => _f = _f.copie(
                    prix: () => v.start <= min && v.end >= max ? null : v)),
              ),
            ),
            const SizedBox(height: 8),
            bascule(
                AppIcone.cocheCercle,
                'Disponibles uniquement',
                _f.disponibles,
                (v) => setState(() => _f = _f.copie(disponibles: v))),
            bascule(AppIcone.etiquette, 'En promotion', _f.offresSeules,
                (v) => setState(() => _f = _f.copie(offresSeules: v))),
          ]),
        ),
      ),
      BarreBasse(
          child: BoutonPrincipal(
              n == 0 ? 'Aucun résultat' : 'Voir ${pluriel(n, 'produit')}',
              onPressed: n == 0 ? null : () => Navigator.pop(context, _f))),
    ]);
  }
}
