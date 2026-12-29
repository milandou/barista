import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/preferences_manager.dart';
import '../models/produit.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';

/// Recherche instantanée, avec suggestions avant et après la saisie.
class RechercheScreen extends StatefulWidget {
  const RechercheScreen({super.key});

  @override
  State<RechercheScreen> createState() => _RechercheScreenState();
}

class _RechercheScreenState extends State<RechercheScreen> {
  final _champ = TextEditingController();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  void _chercher(String t) => setState(() => _champ.value = TextEditingValue(
      text: t, selection: TextSelection.collapsed(offset: t.length)));

  void _ouvrir(Produit p) {
    PreferencesManager.instance.noterRecherche(p.nom);
    ouvrirProduit(context, p, origine: 'recherche');
  }

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([cat, PreferencesManager.instance]),
          builder: (context, _) {
            final texte = _champ.text.trim();
            final resultats = cat.rechercher(texte);
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, Dim.marge, 8),
                child: Row(children: [
                  BoutonIcone(AppIcone.retour,
                      label: 'Retour', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _champ,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: PreferencesManager.instance.noterRecherche,
                      style: AppTextes.corps,
                      cursorColor: AppColors.rougeVif,
                      decoration: InputDecoration(
                        hintText: 'Rechercher un produit',
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 13),
                        prefixIcon: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14),
                            child: Icone(AppIcone.recherche,
                                taille: 20, couleur: AppColors.grisTexte)),
                        prefixIconConstraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        suffixIcon: texte.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Effacer',
                                onPressed: () => _chercher(''),
                                icon: const Icone(AppIcone.fermer,
                                    taille: 18, couleur: AppColors.grisTexte)),
                      ),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: texte.isEmpty
                    ? _accueil(cat)
                    : resultats.isEmpty
                        ? _aucun(cat, texte)
                        : ListView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: resultats.length,
                            itemBuilder: (context, i) => _Resultat(resultats[i],
                                texte: texte,
                                onTap: () => _ouvrir(resultats[i])),
                          ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _puces(List<(String, AppIcone?, String)> l) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
        child: Wrap(spacing: 8, children: [
          for (final (nom, icone, valeur) in l)
            Puce(nom,
                icone: icone, active: false, onTap: () => _chercher(valeur))
        ]),
      );

  Widget _accueil(CatalogueManager cat) {
    final recentes = PreferencesManager.instance.recherches;
    return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (recentes.isNotEmpty) ...[
            TitreSection('Recherches récentes',
                padding: const EdgeInsets.fromLTRB(Dim.marge, 14, 8, 4),
                action: 'Effacer',
                onAction: () => PreferencesManager.instance.modifier(
                    () => PreferencesManager.instance.recherches = [])),
            _puces([for (final r in recentes) (r, AppIcone.horloge, r)]),
          ],
          const TitreSection('Parcourir',
              padding: EdgeInsets.fromLTRB(Dim.marge, 18, 8, 8)),
          _puces([
            for (final c in cat.categories)
              (c.nom, AppIcone.nommee(c.icone), c.nom),
            for (final n in {for (final p in cat.produits) ...p.notes}.take(6))
              (n, null, n),
          ]),
          if (cat.meilleuresVentes.isNotEmpty) ...[
            const TitreSection('Populaires en ce moment',
                padding: EdgeInsets.fromLTRB(Dim.marge, 24, 8, 4)),
            for (final p in cat.meilleuresVentes)
              _Resultat(p, onTap: () => _ouvrir(p)),
          ],
        ]);
  }

  Widget _aucun(CatalogueManager cat, String texte) =>
      ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 36, 32, 8),
          child: Column(children: [
            const PastilleIcone(AppIcone.recherche, taille: 72),
            const SizedBox(height: 18),
            Text('Aucun résultat pour « $texte »',
                textAlign: TextAlign.center, style: AppTextes.titre),
            const SizedBox(height: 6),
            const Text('Vérifiez l\'orthographe ou essayez un mot plus court.',
                textAlign: TextAlign.center, style: AppTextes.secondaire),
          ]),
        ),
        const TitreSection('Vous aimerez peut-être'),
        for (final p in cat.meilleuresVentes)
          _Resultat(p, onTap: () => _ouvrir(p)),
      ]);
}

class _Resultat extends StatelessWidget {
  final Produit produit;
  final String texte;
  final VoidCallback onTap;
  const _Resultat(this.produit, {required this.onTap, this.texte = ''});

  @override
  Widget build(BuildContext context) {
    final f = produit.formatParDefaut;
    final prix = CatalogueManager.instance.prixDe(produit, f);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dim.marge, vertical: 8),
        child: Row(children: [
          Hero(
            tag: 'produit-recherche-${produit.id}',
            child: SizedBox(
                width: 60,
                height: 60,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Vitrine(
                        visuel: produit.visuel,
                        image: produit.image,
                        marge: const EdgeInsets.all(3)))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _nom(),
              const SizedBox(height: 2),
              Text(
                  '${CatalogueManager.instance.nomCategorie(produit.categorie)} · ${produit.disponible ? f.volume : 'Épuisé'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.legende),
            ]),
          ),
          const SizedBox(width: 10),
          Text(fcfa(prix),
              style: AppTextes.corps.copyWith(
                  fontWeight: FontWeight.w700,
                  color: prix < f.prix ? AppColors.rougeVif : AppColors.blanc)),
        ]),
      ),
    );
  }

  /// Nom du produit, partie recherchée mise en couleur.
  Widget _nom() {
    final i = texte.isEmpty
        ? -1
        : CatalogueManager.normaliser(produit.nom)
            .indexOf(CatalogueManager.normaliser(texte));
    if (i < 0) return Text(produit.nom, style: AppTextes.sousTitre);
    final fin = (i + texte.length).clamp(0, produit.nom.length);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: produit.nom.substring(0, i)),
        TextSpan(
            text: produit.nom.substring(i, fin),
            style: const TextStyle(color: AppColors.rougeVif)),
        TextSpan(text: produit.nom.substring(fin)),
      ]),
      style: AppTextes.sousTitre,
    );
  }
}
