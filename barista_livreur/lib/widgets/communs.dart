import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/commande.dart';
import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import 'animations.dart';
import 'icone.dart';

/// 12500 → « 12 500 FCFA » (espaces insécables).
String fcfa(int montant) {
  final s = montant.abs().toString();
  final b = StringBuffer(montant < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('\u00A0');
    b.write(s[i]);
  }
  return '$b\u00A0FCFA';
}

String pluriel(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';

String dateCourte(DateTime d) {
  const mois = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.'
  ];
  return '${d.day} ${mois[d.month - 1]} ${d.year}';
}

String heure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

void afficherMessage(BuildContext context, String texte,
    {AppIcone icone = AppIcone.info,
    Color couleur = AppColors.blanc,
    String? action,
    VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: action == null ? 3 : 5),
      content: Row(children: [
        Icone(icone, taille: 20, couleur: couleur),
        const SizedBox(width: 12),
        Expanded(child: Text(texte)),
      ]),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction!),
    ));
}

void afficherErreur(BuildContext context, Object erreur) =>
    afficherMessage(context, '$erreur',
        icone: erreur is ApiException && erreur.horsLigne
            ? AppIcone.horsLigne
            : AppIcone.alerte,
        couleur: AppColors.rougeVif);

Future<bool> confirmer(BuildContext context,
        {required String titre,
        required String texte,
        required String action}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(titre, style: AppTextes.titre),
        content: Text(texte,
            style: AppTextes.corps.copyWith(color: AppColors.grisTexte)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(foregroundColor: AppColors.grisTexte),
              child: const Text('Retour')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Bouton principal, avec état de chargement et icône facultative.
class BoutonPrincipal extends StatelessWidget {
  final String texte;
  final AppIcone? icone;
  final String? suffixe;
  final bool chargement;
  final VoidCallback? onPressed;
  const BoutonPrincipal(this.texte,
      {super.key,
      this.icone,
      this.suffixe,
      this.chargement = false,
      required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final inactif = onPressed == null;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: chargement ? () {} : onPressed,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: chargement
              ? const SizedBox(
                  key: ValueKey('attente'),
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppColors.blanc,
                      semanticsLabel: 'Chargement'))
              : FittedBox(
                  key: ValueKey(texte),
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icone != null) ...[
                      Icone(icone!,
                          taille: 20,
                          couleur:
                              inactif ? AppColors.grisTexte : AppColors.blanc),
                      const SizedBox(width: 10)
                    ],
                    Text(texte),
                    if (suffixe != null) ...[
                      Container(
                          width: 1,
                          height: 16,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: const Color(0x66FFFFFF)),
                      Text(suffixe!),
                    ],
                  ]),
                ),
        ),
      ),
    );
  }
}

class BoutonSecondaire extends StatelessWidget {
  final String texte;
  final AppIcone? icone;
  final VoidCallback? onPressed;
  final Color couleur;
  const BoutonSecondaire(this.texte,
      {super.key,
      this.icone,
      required this.onPressed,
      this.couleur = AppColors.blanc});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(foregroundColor: couleur),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icone != null) ...[
                Icone(icone!, taille: 20, couleur: couleur),
                const SizedBox(width: 10)
              ],
              Text(texte),
            ]),
          ),
        ),
      );
}

/// Bouton rond de 44 px (zone tactile minimale) avec pastille facultative.
class BoutonIcone extends StatelessWidget {
  final AppIcone icone;
  final String label;
  final VoidCallback? onPressed;
  final int pastille;
  final Color couleur;
  final Color fond;
  final double tailleIcone;
  const BoutonIcone(this.icone,
      {super.key,
      required this.label,
      required this.onPressed,
      this.pastille = 0,
      this.couleur = AppColors.blanc,
      this.fond = AppColors.surface,
      this.tailleIcone = 21});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: pastille > 0 ? '$label, $pastille' : label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        child: Stack(clipBehavior: Clip.none, children: [
          Material(
            color: fond,
            shape:
                const CircleBorder(side: BorderSide(color: AppColors.bordure)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                      child:
                          Icone(icone, taille: tailleIcone, couleur: couleur))),
            ),
          ),
          if (pastille > 0)
            Positioned(right: -3, top: -3, child: Pastille(pastille)),
        ]),
      ),
    );
  }
}

class Pastille extends StatelessWidget {
  final int nombre;
  final bool inverse;
  const Pastille(this.nombre, {super.key, this.inverse = false});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: inverse ? AppColors.blanc : AppColors.rouge,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.fond, width: 1.5),
        ),
        child: Text(
          nombre > 99 ? '99+' : '$nombre',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
              fontSize: 10,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: inverse ? AppColors.rouge : AppColors.blanc),
        ),
      );
}

/// Surface standard des blocs de contenu.
class Carte extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color couleur;
  final Color bordure;
  final VoidCallback? onTap;
  const Carte(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.couleur = AppColors.surface,
      this.bordure = AppColors.bordure,
      this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: couleur,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Dim.rayon),
            side: BorderSide(color: bordure)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class PastilleIcone extends StatelessWidget {
  final AppIcone icone;
  final Color couleur;
  final Color fond;
  final double taille;
  const PastilleIcone(this.icone,
      {super.key,
      this.couleur = AppColors.rougeVif,
      this.fond = AppColors.rougeFond,
      this.taille = 42});

  @override
  Widget build(BuildContext context) => Container(
        width: taille,
        height: taille,
        decoration: BoxDecoration(
            color: fond, borderRadius: BorderRadius.circular(taille * .29)),
        child:
            Center(child: Icone(icone, taille: taille * .5, couleur: couleur)),
      );
}

class TitreSection extends StatelessWidget {
  final String titre;
  final String? sousTitre;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  const TitreSection(this.titre,
      {super.key,
      this.sousTitre,
      this.action,
      this.onAction,
      this.padding = const EdgeInsets.fromLTRB(Dim.marge, 28, 8, 10)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                  header: true, child: Text(titre, style: AppTextes.titre)),
              if (sousTitre != null)
                Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(sousTitre!, style: AppTextes.secondaire)),
            ]),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

/// Étiquette compacte : nouveauté, remise, statut…
class Etiquette extends StatelessWidget {
  final String texte;
  final AppIcone? icone;
  final Color couleur;
  final Color fond;
  const Etiquette(this.texte,
      {super.key,
      this.icone,
      this.couleur = AppColors.blanc,
      this.fond = AppColors.rouge});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration:
            BoxDecoration(color: fond, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[
            Icone(icone!, taille: 12, couleur: couleur),
            const SizedBox(width: 4)
          ],
          Flexible(
              child: Text(texte,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: couleur))),
        ]),
      );
}

class EtiquetteStatut extends StatelessWidget {
  final StatutCommande statut;
  const EtiquetteStatut(this.statut, {super.key});

  static (Color, Color, AppIcone) style(StatutCommande s) => switch (s) {
        StatutCommande.confirmee => (
            AppColors.creme,
            const Color(0xFF2B2520),
            AppIcone.coche
          ),
        StatutCommande.enPreparation => (
            AppColors.attente,
            AppColors.attenteFond,
            AppIcone.boisson
          ),
        StatutCommande.enLivraison => (
            AppColors.info,
            AppColors.infoFond,
            AppIcone.livraison
          ),
        StatutCommande.livree => (
            AppColors.succes,
            AppColors.succesFond,
            AppIcone.cocheCercle
          ),
        StatutCommande.annulee => (
            AppColors.rougeVif,
            AppColors.rougeFond,
            AppIcone.fermer
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (c, f, i) = style(statut);
    return Etiquette(statut.libelle, icone: i, couleur: c, fond: f);
  }
}

/// Prix, avec l'ancien prix barré en cas de remise.
class Prix extends StatelessWidget {
  final int montant;
  final int? avant;
  final double taille;
  const Prix(this.montant, {super.key, this.avant, this.taille = 15});

  @override
  Widget build(BuildContext context) {
    final remise = avant != null && avant! > montant;
    return Semantics(
      label: remise
          ? '${fcfa(montant)} au lieu de ${fcfa(avant!)}'
          : fcfa(montant),
      excludeSemantics: true,
      child: Wrap(
          spacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Un prix ne se coupe jamais sur deux lignes.
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(fcfa(montant),
                    style: TextStyle(
                        fontSize: taille,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: remise ? AppColors.rougeVif : AppColors.blanc))),
            if (remise)
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(fcfa(avant!),
                      style: TextStyle(
                          fontSize: taille * .74,
                          height: 1.2,
                          color: AppColors.grisTexte,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: AppColors.grisTexte))),
          ]),
    );
  }
}

class SelecteurQuantite extends StatelessWidget {
  final int quantite;
  final int min;
  final ValueChanged<int> onChange;
  const SelecteurQuantite(
      {super.key,
      required this.quantite,
      required this.onChange,
      this.min = 1});

  @override
  Widget build(BuildContext context) {
    Widget bouton(AppIcone i, String label, int? valeur) => Semantics(
          button: true,
          enabled: valeur != null,
          label: label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: valeur == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onChange(valeur);
                  },
            radius: 24,
            child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                    child: Icone(i,
                        taille: 18,
                        couleur: valeur == null
                            ? const Color(0xFF5A5A5A)
                            : AppColors.blanc))),
          ),
        );
    return Material(
      color: AppColors.surfaceHaute,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.bordure)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        bouton(
            quantite <= 1 && min == 0 ? AppIcone.corbeille : AppIcone.moins,
            quantite <= 1 && min == 0 ? 'Supprimer' : 'Diminuer',
            quantite > min ? quantite - 1 : null),
        SizedBox(
          width: 26,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, a) => ScaleTransition(
                scale: a, child: FadeTransition(opacity: a, child: child)),
            child: Text('$quantite',
                key: ValueKey(quantite),
                semanticsLabel: 'Quantité $quantite',
                textAlign: TextAlign.center,
                style: AppTextes.sousTitre),
          ),
        ),
        bouton(AppIcone.plus, 'Augmenter', quantite < 99 ? quantite + 1 : null),
      ]),
    );
  }
}

/// Pastille de choix (catégories, filtres).
class Puce extends StatelessWidget {
  final String texte;
  final AppIcone? icone;
  final bool active;
  final VoidCallback onTap;
  const Puce(this.texte,
      {super.key, this.icone, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: active ? AppColors.rouge : AppColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                      color: active ? AppColors.rouge : AppColors.bordure),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icone != null) ...[
                    Icone(icone!,
                        taille: 16,
                        couleur:
                            active ? AppColors.blanc : AppColors.grisTexte),
                    const SizedBox(width: 7)
                  ],
                  Text(texte,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w400,
                          color: active
                              ? AppColors.blanc
                              : const Color(0xFFD0D0D0))),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Bouton radio aux couleurs de l'application.
class PointChoix extends StatelessWidget {
  final bool actif;
  const PointChoix(this.actif, {super.key});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: actif ? AppColors.rougeVif : const Color(0xFF5A5A5A),
                width: actif ? 6.5 : 1.6)),
      );
}

/// Écran ou section sans contenu, avec une porte de sortie.
class EtatVide extends StatelessWidget {
  final AppIcone icone;
  final String titre;
  final String texte;
  final String? action;
  final VoidCallback? onAction;
  const EtatVide(
      {super.key,
      required this.icone,
      required this.titre,
      required this.texte,
      this.action,
      this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Apparition(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                PastilleIcone(icone, taille: 84),
                const SizedBox(height: 22),
                Text(titre,
                    textAlign: TextAlign.center, style: AppTextes.titre),
                const SizedBox(height: 8),
                Text(texte,
                    textAlign: TextAlign.center,
                    style:
                        AppTextes.corps.copyWith(color: AppColors.grisTexte)),
                if (action != null) ...[
                  const SizedBox(height: 24),
                  BoutonPrincipal(action!, onPressed: onAction)
                ],
              ]),
            ),
          ),
        ),
      );
}

class EtatErreur extends StatelessWidget {
  final ApiException erreur;
  final VoidCallback onReessayer;
  const EtatErreur(
      {super.key, required this.erreur, required this.onReessayer});

  @override
  Widget build(BuildContext context) => EtatVide(
        icone: erreur.horsLigne ? AppIcone.horsLigne : AppIcone.alerte,
        titre: erreur.horsLigne
            ? 'Vous êtes hors ligne'
            : 'Un problème est survenu',
        texte: erreur.message,
        action: 'Réessayer',
        onAction: onReessayer,
      );
}

/// Champ de formulaire avec libellé visible en permanence.
class ChampTexte extends StatefulWidget {
  final String label;
  final String hint;
  final AppIcone? icone;
  final TextEditingController controller;
  final TextInputType? clavier;
  final List<TextInputFormatter>? formats;
  final String? Function(String)? validateur;
  final bool motDePasse;
  final int lignes;
  final int? longueurMax;
  final Iterable<String>? autofill;
  final TextInputAction action;
  final VoidCallback? onValide;
  final TextCapitalization majuscules;

  const ChampTexte({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.icone,
    this.clavier,
    this.formats,
    this.validateur,
    this.motDePasse = false,
    this.lignes = 1,
    this.longueurMax,
    this.autofill,
    this.action = TextInputAction.next,
    this.onValide,
    this.majuscules = TextCapitalization.none,
  });

  @override
  State<ChampTexte> createState() => _ChampTexteState();
}

class _ChampTexteState extends State<ChampTexte> {
  final _champ = GlobalKey<FormFieldState<String>>();
  bool _cache = true;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
            child: Text(widget.label,
                style: AppTextes.corps
                    .copyWith(fontSize: 13, fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        Semantics(
          label: widget.label,
          child: TextFormField(
            key: _champ,
            // Une erreur affichée disparaît dès que la saisie devient valide.
            onChanged: (_) {
              if (_champ.currentState?.hasError ?? false) {
                _champ.currentState!.validate();
              }
            },
            controller: widget.controller,
            keyboardType: widget.clavier,
            inputFormatters: [
              ...?widget.formats,
              if (widget.longueurMax != null)
                LengthLimitingTextInputFormatter(widget.longueurMax)
            ],
            obscureText: widget.motDePasse && _cache,
            minLines: 1,
            maxLines: widget.lignes,
            autofillHints: widget.autofill,
            textInputAction:
                widget.lignes > 1 ? TextInputAction.newline : widget.action,
            textCapitalization: widget.majuscules,
            onFieldSubmitted: (_) => widget.onValide?.call(),
            validator: widget.validateur == null
                ? null
                : (v) => widget.validateur!((v ?? '').trim()),
            style: AppTextes.corps,
            cursorColor: AppColors.rougeVif,
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: widget.icone == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Icone(widget.icone!,
                          taille: 20, couleur: AppColors.grisTexte)),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              suffixIcon: !widget.motDePasse
                  ? null
                  // Hors du parcours de saisie : « Suivant » doit passer au
                  // champ d'après, pas à ce bouton.
                  : ExcludeFocus(
                      child: IconButton(
                        tooltip: _cache
                            ? 'Afficher le mot de passe'
                            : 'Masquer le mot de passe',
                        onPressed: () => setState(() => _cache = !_cache),
                        icon: Icone(_cache ? AppIcone.oeil : AppIcone.oeilBarre,
                            taille: 20, couleur: AppColors.grisTexte),
                      ),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}

String? validerTelephone(String v) => v.isEmpty
    ? 'Veuillez saisir votre numéro'
    : (v.length < 8 || v.length > 15 ? 'Numéro invalide' : null);

/// Barre d'action fixée en bas d'écran.
class BarreBasse extends StatelessWidget {
  final Widget child;
  const BarreBasse({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            color: Color(0xFF0C0C0C),
            border: Border(top: BorderSide(color: AppColors.bordure))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Dim.marge, 14, Dim.marge, 14),
            child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: child)),
          ),
        ),
      );
}

/// Barre de titre avec retour cohérent avec le jeu d'icônes.
PreferredSizeWidget barreTitre(BuildContext context, String titre,
        {List<Widget> actions = const []}) =>
    AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: Navigator.canPop(context)
          ? Center(
              child: BoutonIcone(AppIcone.retour,
                  label: 'Retour',
                  onPressed: () => Navigator.maybePop(context)))
          : null,
      title: FittedBox(fit: BoxFit.scaleDown, child: Text(titre)),
      actions: [...actions, const SizedBox(width: 12)],
    );

/// Ligne « libellé … montant » des récapitulatifs.
class LigneMontant extends StatelessWidget {
  final String label;
  final String valeur;
  final Color couleur;
  final bool fort;
  const LigneMontant(this.label, this.valeur,
      {super.key, this.couleur = AppColors.blanc, this.fort = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: fort
                      ? AppTextes.sousTitre
                      : AppTextes.corps.copyWith(color: AppColors.grisTexte))),
          Text(valeur,
              style: fort
                  ? AppTextes.titre
                  : AppTextes.corps
                      .copyWith(color: couleur, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// « à l'instant », « il y a 12 min », puis l'heure ou la date.
String depuis(DateTime d) {
  final maintenant = DateTime.now();
  final m = maintenant.difference(d).inMinutes;
  if (m < 1) return 'à l\'instant';
  if (m < 60) return 'il y a $m min';
  final memeJour = d.year == maintenant.year &&
      d.month == maintenant.month &&
      d.day == maintenant.day;
  return memeJour ? 'à ${heure(d)}' : '${dateCourte(d)}, ${heure(d)}';
}

/// Colonne de contenu limitée en largeur sur tablette.
class Colonne extends StatelessWidget {
  final Widget child;
  const Colonne({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720), child: child));
}

/// Titre d'un onglet, avec ses boutons.
class EnTete extends StatelessWidget {
  final String titre;
  final List<Widget> actions;
  const EnTete(this.titre, {super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Dim.marge, 16, Dim.marge, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(children: [
            Expanded(
                child: Semantics(
                    header: true, child: Text(titre, style: AppTextes.ecran))),
            for (final a in actions) ...[const SizedBox(width: 10), a],
          ]),
        ),
      );
}

/// Onglets internes à un écran.
class Segments extends StatelessWidget {
  final List<String> libelles;
  final int actif;
  final ValueChanged<int> onChange;
  const Segments(
      {super.key,
      required this.libelles,
      required this.actif,
      required this.onChange});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: Dim.marge),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.bordure)),
        child: Row(children: [
          for (final (i, l) in libelles.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == actif,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChange(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: i == actif
                            ? AppColors.rouge
                            : const Color(0x00000000),
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(l,
                        textAlign: TextAlign.center,
                        style: AppTextes.sousTitre.copyWith(
                            fontSize: 14,
                            color: i == actif
                                ? AppColors.blanc
                                : AppColors.grisTexte)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Champ de recherche : prévient après une courte pause de frappe.
class ChampRecherche extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChange;
  const ChampRecherche({super.key, required this.hint, required this.onChange});

  @override
  State<ChampRecherche> createState() => _ChampRechercheState();
}

class _ChampRechercheState extends State<ChampRecherche> {
  final _texte = TextEditingController();
  Timer? _pause;

  @override
  void dispose() {
    _pause?.cancel();
    _texte.dispose();
    super.dispose();
  }

  void _saisie(String v) {
    setState(() {});
    _pause?.cancel();
    _pause = Timer(
        const Duration(milliseconds: 350), () => widget.onChange(v.trim()));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
        child: Semantics(
          label: widget.hint,
          child: TextField(
            controller: _texte,
            onChanged: _saisie,
            textInputAction: TextInputAction.search,
            style: AppTextes.corps,
            cursorColor: AppColors.rougeVif,
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Icone(AppIcone.recherche,
                      taille: 20, couleur: AppColors.grisTexte)),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              suffixIcon: _texte.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      onPressed: () {
                        _texte.clear();
                        _saisie('');
                      },
                      icon: const Icone(AppIcone.fermer,
                          taille: 18, couleur: AppColors.grisTexte)),
            ),
          ),
        ),
      );
}

/// Liste de blocs gris pendant un premier chargement.
class ListeSquelette extends StatelessWidget {
  final double hauteur;
  const ListeSquelette({super.key, this.hauteur = 110});

  @override
  Widget build(BuildContext context) => ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(Dim.marge),
          children: [
            for (var i = 0; i < 6; i++)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Squelette(hauteur: hauteur))
          ]);
}

/// Contenu seul (vide, erreur) que l'on peut quand même tirer pour actualiser.
class PleinEcran extends StatelessWidget {
  final Widget child;
  const PleinEcran({super.key, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: c.maxHeight, child: child)));
}

/// Interrupteur avec son libellé ; toute la ligne est tactile.
class LigneInterrupteur extends StatelessWidget {
  final String titre;
  final String? detail;
  final bool valeur;
  final ValueChanged<bool>? onChange;
  const LigneInterrupteur(
      {super.key,
      required this.titre,
      this.detail,
      required this.valeur,
      required this.onChange});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: onChange == null ? null : () => onChange!(!valeur),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(titre, style: AppTextes.sousTitre),
                    if (detail != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(detail!, style: AppTextes.secondaire)),
                  ])),
              const SizedBox(width: 12),
              Switch(value: valeur, onChanged: onChange),
            ]),
          ),
        ),
      );
}

/// Numéro de téléphone à copier.
class LigneContact extends StatelessWidget {
  final AppIcone icone;
  final String role;
  final String nom;
  final String telephone;
  final Color couleur;
  final Color fond;
  const LigneContact(
      {super.key,
      required this.icone,
      required this.role,
      required this.nom,
      required this.telephone,
      this.couleur = AppColors.rougeVif,
      this.fond = AppColors.rougeFond});

  @override
  Widget build(BuildContext context) => Row(children: [
        PastilleIcone(icone, couleur: couleur, fond: fond),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(role, style: AppTextes.legende),
            Text(nom, style: AppTextes.sousTitre),
            Text(telephone, style: AppTextes.secondaire),
          ]),
        ),
        BoutonIcone(AppIcone.copier,
            label: 'Copier le numéro de $nom',
            fond: AppColors.surfaceHaute, onPressed: () async {
          await Clipboard.setData(ClipboardData(text: telephone));
          if (context.mounted) {
            afficherMessage(context, 'Numéro copié',
                icone: AppIcone.coche, couleur: AppColors.succes);
          }
        }),
      ]);
}

/// Les données affichées datent de la dernière connexion réussie.
class BandeauHorsLigne extends StatelessWidget {
  const BandeauHorsLigne({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
            color: AppColors.attenteFond,
            borderRadius: BorderRadius.circular(Dim.rayonPetit)),
        child: Row(children: [
          const Icone(AppIcone.horsLigne,
              taille: 18, couleur: AppColors.attente),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  'Actualisation interrompue. Nouvel essai automatique…',
                  style: AppTextes.legende.copyWith(color: AppColors.attente))),
        ]),
      );
}

/// Initiales dans un cercle.
String initiales(String nom) {
  final mots = nom.trim().split(RegExp(r'\s+')).where((m) => m.isNotEmpty);
  return mots.take(2).map((m) => m[0].toUpperCase()).join();
}

class Avatar extends StatelessWidget {
  final String nom;
  final double taille;
  const Avatar(this.nom, {super.key, this.taille = 46});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: taille,
          height: taille,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: AppColors.rougeFond,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.rouge)),
          child: Text(initiales(nom),
              textScaler: TextScaler.noScaling,
              style: AppTextes.sousTitre.copyWith(fontSize: taille * .33)),
        ),
      );
}
