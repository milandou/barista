import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/catalogue_manager.dart';
import '../models/produit.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

/// Happy Hour et frais de livraison, appliqués aussitôt par le serveur.
class PromotionsScreen extends StatefulWidget {
  const PromotionsScreen({super.key});

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  final _form = GlobalKey<FormState>();
  final _frais = TextEditingController();
  bool _charge = false;
  bool _envoi = false;
  ApiException? _erreur;

  bool _actif = false;
  RangeValues _heures = const RangeValues(15, 17);
  int _remise = 20;
  Set<String> _categories = {};

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _frais.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      final r = await AdminApi.instance.reglages();
      if (!mounted) return;
      setState(() {
        _actif = r.happyActif;
        _heures = RangeValues(r.debut.toDouble(), r.fin.toDouble());
        _remise = r.remise;
        _categories = r.categories.toSet();
        _frais.text = '${r.fraisLivraison}';
        _charge = true;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e);
    }
  }

  Future<void> _enregistrer() async {
    if (_envoi || !_form.currentState!.validate()) return;
    if (_actif && _categories.isEmpty) {
      return afficherMessage(context, 'Choisissez au moins une catégorie.',
          icone: AppIcone.alerte, couleur: AppColors.rougeVif);
    }
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      await AdminApi.instance.modifierReglages(Reglages(
          happyActif: _actif,
          debut: _heures.start.round(),
          fin: _heures.end.round(),
          remise: _remise,
          categories: _categories.toList(),
          fraisLivraison: int.parse(_frais.text)));
      if (!mounted) return;
      afficherMessage(context, 'Réglages enregistrés',
          icone: AppIcone.coche, couleur: AppColors.succes);
    } on ApiException catch (e) {
      if (mounted) afficherErreur(context, e);
    }
    if (mounted) setState(() => _envoi = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreTitre(context, 'Happy Hour et livraison'),
        body: !_charge
            ? (_erreur == null
                ? const ListeSquelette(hauteur: 180)
                : EtatErreur(
                    erreur: _erreur!,
                    onReessayer: () {
                      setState(() => _erreur = null);
                      _charger();
                    }))
            : Form(key: _form, child: _contenu()),
        bottomNavigationBar: !_charge
            ? null
            : BarreBasse(
                child: BoutonPrincipal('Enregistrer',
                    chargement: _envoi, onPressed: _enregistrer)),
      );

  Widget _contenu() {
    final debut = _heures.start.round(), fin = _heures.end.round();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
      child: Colonne(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Carte(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LigneInterrupteur(
                  titre: 'Happy Hour',
                  detail: _actif
                      ? 'Tous les jours, de $debut h à $fin h : -$_remise %'
                      : 'Aucune remise horaire',
                  valeur: _actif,
                  onChange: (v) => setState(() => _actif = v)),
              if (_actif) ...[
                const Divider(height: 28),
                Row(children: [
                  const Expanded(
                      child: Text('Horaires', style: AppTextes.sousTitre)),
                  Text('$debut h – $fin h', style: AppTextes.sousTitre),
                ]),
                RangeSlider(
                    values: _heures,
                    max: 24,
                    divisions: 24,
                    labels: RangeLabels('$debut h', '$fin h'),
                    activeColor: AppColors.rouge,
                    inactiveColor: AppColors.bordure,
                    onChanged: (v) {
                      if (v.end - v.start >= 1) setState(() => _heures = v);
                    }),
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(
                      child: Text('Remise', style: AppTextes.sousTitre)),
                  Text('-$_remise %',
                      style: AppTextes.sousTitre
                          .copyWith(color: AppColors.rougeVif)),
                ]),
                Slider(
                    value: _remise.toDouble().clamp(5, 90),
                    min: 5,
                    max: 90,
                    divisions: 17,
                    label: '$_remise %',
                    activeColor: AppColors.rouge,
                    inactiveColor: AppColors.bordure,
                    onChanged: (v) => setState(() => _remise = v.round())),
                const SizedBox(height: 8),
                const Text('Catégories concernées', style: AppTextes.sousTitre),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  for (final c in CatalogueManager.instance.categories)
                    Puce(c.nom,
                        icone: AppIcone.nommee(c.icone),
                        active: _categories.contains(c.id),
                        onTap: () => setState(() => _categories.contains(c.id)
                            ? _categories.remove(c.id)
                            : _categories.add(c.id))),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 24),
          ChampTexte(
              label: 'Frais de livraison (FCFA)',
              hint: '0 pour une livraison gratuite',
              icone: AppIcone.livraison,
              controller: _frais,
              clavier: TextInputType.number,
              longueurMax: 6,
              formats: [FilteringTextInputFormatter.digitsOnly],
              action: TextInputAction.done,
              validateur: (v) =>
                  int.tryParse(v) == null ? 'Montant invalide' : null),
          const Text(
              'Les clients voient ces changements à la prochaine ouverture ou actualisation du catalogue. Les commandes déjà passées ne changent pas.',
              style: AppTextes.secondaire),
        ]),
      ),
    );
  }
}
