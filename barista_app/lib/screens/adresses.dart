import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/utilisateur_manager.dart';
import '../models/compte.dart';
import '../services/barista_api.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

AppIcone iconeAdresse(TypeAdresse t) => switch (t) {
      TypeAdresse.domicile => AppIcone.maison,
      TypeAdresse.bureau => AppIcone.bureau,
      TypeAdresse.autre => AppIcone.position,
    };

/// Ouvre le formulaire ; renvoie l'adresse enregistrée, ou `null`.
Future<Adresse?> saisirAdresse(BuildContext context, [Adresse? a]) =>
    Navigator.of(context).push<Adresse>(
        MaterialPageRoute(builder: (_) => AdresseFormScreen(adresse: a)));

class AdressesScreen extends StatelessWidget {
  const AdressesScreen({super.key});

  Future<void> _supprimer(BuildContext context, Adresse a) async {
    if (!await confirmer(context,
        titre: 'Supprimer « ${a.libelle} » ?',
        texte: 'Vos commandes passées ne changent pas.',
        action: 'Supprimer')) return;
    try {
      await UtilisateurManager.instance.supprimerAdresse(a.id);
    } on ApiException catch (e) {
      if (context.mounted) afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = UtilisateurManager.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final Widget corps;
        if (!m.adressesChargees && m.erreurAdresses != null) {
          corps = EtatErreur(
              erreur: m.erreurAdresses!, onReessayer: m.chargerAdresses);
        } else if (!m.adressesChargees) {
          corps = ListView(
              padding: const EdgeInsets.all(Dim.marge),
              children: const [
                Squelette(hauteur: 96),
                SizedBox(height: 12),
                Squelette(hauteur: 96)
              ]);
        } else if (m.adresses.isEmpty) {
          corps = EtatVide(
            icone: AppIcone.position,
            titre: 'Aucune adresse',
            texte:
                'Enregistrez votre domicile ou votre bureau pour commander plus vite.',
            action: 'Ajouter une adresse',
            onAction: () => saisirAdresse(context),
          );
        } else {
          corps = ListView.separated(
            padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 24),
            itemCount: m.adresses.length,
            separatorBuilder: (context, i) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final a = m.adresses[i];
              return Carte(
                onTap: () => saisirAdresse(context, a),
                padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
                child: Row(children: [
                  PastilleIcone(iconeAdresse(a.type)),
                  const SizedBox(width: 14),
                  Expanded(child: ResumeAdresse(a)),
                  IconButton(
                      tooltip: 'Supprimer ${a.libelle}',
                      onPressed: () => _supprimer(context, a),
                      icon: const Icone(AppIcone.corbeille,
                          taille: 20, couleur: AppColors.grisTexte)),
                ]),
              );
            },
          );
        }
        return Scaffold(
          appBar: barreTitre(context, 'Mes adresses'),
          body: corps,
          bottomNavigationBar: m.adressesChargees && m.adresses.isNotEmpty
              ? BarreBasse(
                  child: BoutonPrincipal('Ajouter une adresse',
                      icone: AppIcone.plus,
                      onPressed: () => saisirAdresse(context)))
              : null,
        );
      },
    );
  }
}

class ResumeAdresse extends StatelessWidget {
  final Adresse a;
  const ResumeAdresse(this.a, {super.key});

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a.libelle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextes.sousTitre),
        const SizedBox(height: 3),
        Text('${a.quartier}, ${a.detail}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextes.secondaire),
        Text(a.telephone, style: AppTextes.secondaire),
      ]);
}

class AdresseFormScreen extends StatefulWidget {
  final Adresse? adresse;
  const AdresseFormScreen({super.key, this.adresse});

  @override
  State<AdresseFormScreen> createState() => _AdresseFormScreenState();
}

class _AdresseFormScreenState extends State<AdresseFormScreen> {
  final _form = GlobalKey<FormState>();
  late TypeAdresse _type = widget.adresse?.type ?? TypeAdresse.domicile;
  late final _libelle = TextEditingController(
      text: widget.adresse?.libelle ?? TypeAdresse.domicile.libelle);
  late final _quartier = TextEditingController(text: widget.adresse?.quartier);
  late final _detail = TextEditingController(text: widget.adresse?.detail);
  late final _telephone = TextEditingController(
      text: widget.adresse?.telephone ??
          UtilisateurManager.instance.utilisateur.telephone);
  bool _envoi = false;

  @override
  void dispose() {
    for (final c in [_libelle, _quartier, _detail, _telephone]) {
      c.dispose();
    }
    super.dispose();
  }

  void _choisir(TypeAdresse t) => setState(() {
        // Le nom suit le type tant que le client ne l'a pas personnalisé.
        if (TypeAdresse.values.any((x) => x.libelle == _libelle.text)) {
          _libelle.text = t.libelle;
        }
        _type = t;
      });

  Future<void> _enregistrer() async {
    if (_envoi || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _envoi = true);
    try {
      final r = await UtilisateurManager.instance.enregistrerAdresse(Adresse(
        id: widget.adresse?.id ?? '',
        type: _type,
        libelle: _libelle.text.trim(),
        quartier: _quartier.text.trim(),
        detail: _detail.text.trim(),
        telephone: _telephone.text.trim(),
      ));
      if (mounted) Navigator.pop(context, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreTitre(
            context,
            widget.adresse == null
                ? 'Nouvelle adresse'
                : 'Modifier l\'adresse'),
        body: Form(
          key: _form,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 24),
              children: [
                Wrap(spacing: 8, children: [
                  for (final t in TypeAdresse.values)
                    Puce(t.libelle,
                        icone: iconeAdresse(t),
                        active: t == _type,
                        onTap: () => _choisir(t))
                ]),
                const SizedBox(height: 18),
                ChampTexte(
                    label: 'Nom de l\'adresse',
                    hint: 'Maison, bureau…',
                    controller: _libelle,
                    longueurMax: 60,
                    majuscules: TextCapitalization.sentences,
                    validateur: (v) =>
                        v.isEmpty ? 'Donnez un nom à cette adresse' : null),
                ChampTexte(
                    label: 'Quartier',
                    hint: 'Quartier ou arrondissement',
                    icone: AppIcone.position,
                    controller: _quartier,
                    longueurMax: 80,
                    majuscules: TextCapitalization.words,
                    validateur: (v) =>
                        v.length < 2 ? 'Indiquez le quartier' : null),
                ChampTexte(
                    label: 'Rue et repères',
                    hint: 'Rue, numéro, étage, point de repère…',
                    controller: _detail,
                    lignes: 3,
                    longueurMax: 200,
                    majuscules: TextCapitalization.sentences,
                    validateur: (v) => v.length < 3
                        ? 'Aidez le livreur à vous trouver'
                        : null),
                ChampTexte(
                  label: 'Téléphone à la réception',
                  hint: 'Ex : 06 12 34 56 78',
                  icone: AppIcone.telephone,
                  controller: _telephone,
                  clavier: TextInputType.phone,
                  formats: [FilteringTextInputFormatter.digitsOnly],
                  validateur: validerTelephone,
                  action: TextInputAction.done,
                  onValide: _enregistrer,
                ),
              ]),
        ),
        bottomNavigationBar: BarreBasse(
            child: BoutonPrincipal('Enregistrer l\'adresse',
                chargement: _envoi, onPressed: _enregistrer)),
      );
}
