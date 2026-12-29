import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'edition_produit.dart';

class ProduitsScreen extends StatefulWidget {
  const ProduitsScreen({super.key});

  @override
  State<ProduitsScreen> createState() => _ProduitsScreenState();
}

class _ProduitsScreenState extends State<ProduitsScreen> {
  String _recherche = '';
  String? _categorie;

  void _ouvrir([Produit? p]) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditionProduitScreen(produit: p)));

  @override
  Widget build(BuildContext context) {
    final m = CatalogueManager.instance;
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: ListenableBuilder(
          listenable: m,
          builder: (context, _) {
            final categorie =
                m.categories.any((c) => c.id == _categorie) ? _categorie : null;
            final q = _recherche.toLowerCase();
            final l = m.produits
                .where((p) =>
                    (categorie == null || p.categorie == categorie) &&
                    (q.isEmpty ||
                        '${p.nom} ${p.marque}'.toLowerCase().contains(q)))
                .toList();
            return Column(children: [
              EnTete('Produits', actions: [
                BoutonIcone(AppIcone.plus,
                    label: 'Ajouter un produit',
                    fond: AppColors.rouge,
                    onPressed: m.charge ? _ouvrir : null),
              ]),
              ChampRecherche(
                  hint: 'Rechercher un produit',
                  onChange: (v) => setState(() => _recherche = v)),
              const SizedBox(height: 6),
              if (m.charge)
                SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
                    child: Row(children: [
                      Puce('Tous',
                          active: categorie == null,
                          onTap: () => setState(() => _categorie = null)),
                      for (final c in m.categories)
                        Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Puce(c.nom,
                                icone: AppIcone.nommee(c.icone),
                                active: categorie == c.id,
                                onTap: () =>
                                    setState(() => _categorie = c.id))),
                    ]),
                  ),
                ),
              Expanded(
                child: !m.charge
                    ? (m.erreur == null
                        ? const ListeSquelette(hauteur: 90)
                        : EtatErreur(erreur: m.erreur!, onReessayer: m.charger))
                    : RefreshIndicator(
                        onRefresh: m.charger,
                        color: AppColors.rougeVif,
                        backgroundColor: AppColors.surfaceHaute,
                        child: l.isEmpty
                            ? PleinEcran(
                                child: EtatVide(
                                    icone: AppIcone.boisson,
                                    titre: 'Aucun produit',
                                    texte: q.isEmpty
                                        ? 'Ajoutez votre premier produit dans cette catégorie.'
                                        : 'Aucun produit ne correspond à « $_recherche ».',
                                    action:
                                        q.isEmpty ? 'Ajouter un produit' : null,
                                    onAction: _ouvrir))
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                    Dim.marge, 8, Dim.marge, 24),
                                itemCount: l.length,
                                separatorBuilder: (context, i) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, i) => _Ligne(
                                    key: ValueKey(l[i].id),
                                    produit: l[i],
                                    onTap: () => _ouvrir(l[i])),
                              ),
                      ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _Ligne extends StatefulWidget {
  final Produit produit;
  final VoidCallback onTap;
  const _Ligne({super.key, required this.produit, required this.onTap});

  @override
  State<_Ligne> createState() => _LigneState();
}

class _LigneState extends State<_Ligne> {
  bool? _demande;

  Future<void> _basculer(bool v) async {
    setState(() => _demande = v);
    try {
      await CatalogueManager.instance.disponibilite(widget.produit.id, v);
    } on ApiException catch (e) {
      if (mounted) afficherErreur(context, e);
    }
    if (mounted) setState(() => _demande = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.produit;
    final dispo = _demande ?? p.disponible;
    return Carte(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: widget.onTap,
      child: Row(children: [
        Opacity(
          opacity: dispo ? 1 : .45,
          child: SizedBox.square(
              dimension: 62,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Vitrine(
                      visuel: p.visuel,
                      image: p.image,
                      marge: const EdgeInsets.all(4)))),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.nom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextes.sousTitre),
            const SizedBox(height: 2),
            Text(
                '${p.formats.length > 1 ? 'dès ' : ''}${fcfa(p.prixMin)} · ${pluriel(p.formats.length, 'format')}',
                style: AppTextes.secondaire),
            if (p.remise > 0 || p.nouveau || !dispo) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (!dispo)
                  const Etiquette('Épuisé',
                      couleur: AppColors.attente, fond: AppColors.attenteFond),
                if (p.remise > 0) Etiquette('-${p.remise} %'),
                if (p.nouveau)
                  const Etiquette('Nouveau',
                      couleur: AppColors.noir, fond: AppColors.creme),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 6),
        Semantics(
          label: '${p.nom} disponible',
          child: Switch(
              value: dispo, onChanged: _demande == null ? _basculer : null),
        ),
      ]),
    );
  }
}
