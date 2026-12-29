import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// Jeu d'icônes unique de l'application : SVG 24×24, trait 1,75, bouts ronds.
/// Les versions pleines sont réservées aux états actifs.
///
/// Règle pour ajouter un SVG : `viewBox="0 0 24 24"`, une seule couleur et
/// aucun fond, car la teinte est appliquée à toute la surface peinte.
enum AppIcone {
  accueil('home_ligne'),
  accueilPlein('home'),
  boisson('boisson_ligne'),
  boissonPlein('boisson'),
  commande('commande_ligne'),
  commandePlein('commande'),
  profil('user_ligne'),
  profilPlein('user'),
  sac('sac_ligne'),
  sacPlein('cart'),
  recherche('recherche'),
  cloche('cloche'),
  coeur('coeur'),
  coeurPlein('coeur_plein'),
  plus('plus'),
  moins('moins'),
  fermer('fermer'),
  retour('retour'),
  chevronDroite('chevron_droite'),
  chevronBas('chevron_bas'),
  flecheDroite('fleche_droite'),
  coche('coche'),
  cocheCercle('coche_cercle'),
  corbeille('corbeille'),
  crayon('crayon'),
  filtres('filtres'),
  tri('tri'),
  position('position'),
  maison('maison'),
  bureau('bureau'),
  livraison('livraison'),
  telephone('telephone'),
  email('email'),
  cadenas('cadenas'),
  oeil('oeil'),
  oeilBarre('oeil_barre'),
  flamme('flamme'),
  etincelle('etincelle'),
  etiquette('etiquette'),
  pack('pack'),
  chaud('chaud'),
  froid('froid'),
  snack('snack'),
  grille('grille'),
  billet('billet'),
  mobile('mobile'),
  horloge('horloge'),
  bouclier('bouclier'),
  copier('copier'),
  repeter('repeter'),
  reglages('reglages'),
  info('info'),
  alerte('alerte'),
  horsLigne('hors_ligne'),
  deconnexion('deconnexion'),
  personnes('personnes'),
  personnesPlein('personnes_plein'),
  photo('photo');

  final String fichier;
  const AppIcone(this.fichier);

  String get chemin => 'assets/icons/$fichier.svg';

  /// Icône nommée par le serveur (catégories, paiements).
  static AppIcone nommee(String nom, {AppIcone defaut = boisson}) =>
      values.firstWhere((i) => i.fichier == nom, orElse: () => defaut);
}

class Icone extends StatelessWidget {
  final AppIcone icone;
  final double taille;
  final Color couleur;

  const Icone(this.icone,
      {super.key, this.taille = 22, this.couleur = AppColors.blanc});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        icone.chemin,
        width: taille,
        height: taille,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(couleur, BlendMode.srcIn),
      );
}
