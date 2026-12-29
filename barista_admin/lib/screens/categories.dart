import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  void _ouvrir(BuildContext context, [Categorie? c]) =>
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _Edition(categorie: c));

  @override
  Widget build(BuildContext context) {
    final m = CatalogueManager.instance;
    return Scaffold(
      appBar: barreTitre(context, 'Catégories', actions: [
        Center(
            child: BoutonIcone(AppIcone.plus,
                label: 'Ajouter une catégorie',
                fond: AppColors.rouge,
                onPressed: () => _ouvrir(context))),
      ]),
      body: ListenableBuilder(
        listenable: m,
        builder: (context, _) => !m.charge && m.erreur != null
            ? EtatErreur(erreur: m.erreur!, onReessayer: m.charger)
            : Colonne(
                child: ListView(
                    padding:
                        const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
                    children: [
                      for (final c in m.categories)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Carte(
                            onTap: () => _ouvrir(context, c),
                            child: Row(children: [
                              PastilleIcone(AppIcone.nommee(c.icone)),
                              const SizedBox(width: 14),
                              Expanded(
                                  child:
                                      Text(c.nom, style: AppTextes.sousTitre)),
                              Text(
                                  pluriel(
                                      m.produits
                                          .where((p) => p.categorie == c.id)
                                          .length,
                                      'produit'),
                                  style: AppTextes.secondaire),
                              const SizedBox(width: 10),
                              const Icone(AppIcone.crayon,
                                  taille: 18, couleur: AppColors.grisTexte),
                            ]),
                          ),
                        ),
                    ]),
              ),
      ),
    );
  }
}

class _Edition extends StatefulWidget {
  final Categorie? categorie;
  const _Edition({this.categorie});

  @override
  State<_Edition> createState() => _EditionState();
}

class _EditionState extends State<_Edition> {
  /// Icônes que l'application cliente sait aussi afficher.
  static const _icones = [
    AppIcone.chaud,
    AppIcone.froid,
    AppIcone.snack,
    AppIcone.pack,
    AppIcone.boisson,
    AppIcone.etincelle,
    AppIcone.flamme,
    AppIcone.coeur,
  ];

  final _form = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.categorie?.nom);
  late AppIcone _icone = AppIcone.nommee(widget.categorie?.icone ?? '');
  String? _erreur;
  bool _envoi = false;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Future<void> _executer(Future<void> Function() action) async {
    if (_envoi) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      // Affichée dans la feuille : un message en bas serait caché derrière.
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = e.message;
        });
      }
    }
  }

  void _enregistrer() {
    if (!_form.currentState!.validate()) return;
    _executer(() => CatalogueManager.instance.enregistrerCategorie(
        widget.categorie?.id, _nom.text.trim(), _icone.fichier));
  }

  Future<void> _supprimer() async {
    final c = widget.categorie!;
    if (!await confirmer(context,
        titre: 'Supprimer « ${c.nom} » ?',
        texte: 'Cette action est définitive.',
        action: 'Supprimer')) return;
    if (!mounted) return;
    _executer(() => CatalogueManager.instance.supprimerCategorie(c.id));
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            Dim.marge,
            0,
            Dim.marge,
            20 +
                MediaQuery.viewInsetsOf(context).bottom +
                MediaQuery.paddingOf(context).bottom),
        child: Form(
          key: _form,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                widget.categorie == null
                    ? 'Nouvelle catégorie'
                    : 'Modifier la catégorie',
                style: AppTextes.titre),
            const SizedBox(height: 18),
            ChampTexte(
                label: 'Nom',
                hint: 'Ex : Thés',
                controller: _nom,
                longueurMax: 60,
                majuscules: TextCapitalization.sentences,
                action: TextInputAction.done,
                validateur: (v) => v.isEmpty ? 'À remplir' : null),
            const Text('Icône', style: AppTextes.sousTitre),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final i in _icones)
                Semantics(
                  button: true,
                  selected: i == _icone,
                  label: 'Icône ${i.name}',
                  child: GestureDetector(
                    onTap: () => setState(() => _icone = i),
                    child: PastilleIcone(i,
                        taille: 50,
                        couleur:
                            i == _icone ? AppColors.blanc : AppColors.grisTexte,
                        fond: i == _icone
                            ? AppColors.rouge
                            : AppColors.surfaceHaute),
                  ),
                ),
            ]),
            if (_erreur != null)
              Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(_erreur!,
                      style:
                          AppTextes.corps.copyWith(color: AppColors.rougeVif))),
            const SizedBox(height: 22),
            BoutonPrincipal('Enregistrer',
                chargement: _envoi, onPressed: _enregistrer),
            if (widget.categorie != null) ...[
              const SizedBox(height: 10),
              BoutonSecondaire('Supprimer',
                  couleur: AppColors.rougeVif,
                  onPressed: _envoi ? null : _supprimer),
            ],
          ]),
        ),
      );
}
