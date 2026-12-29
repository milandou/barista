import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'communs.dart';
import 'icone.dart';

/// Hauteur du carrousel, à la taille de texte du téléphone.
double hauteurBanniere(BuildContext context) =>
    130 + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5).scale(74);

/// Image de l'application, ou photo envoyée depuis l'administration.
ImageProvider imageBanniere(String source) =>
    source.startsWith('https://') || source.startsWith('http://')
        ? NetworkImage(source)
        : AssetImage(source) as ImageProvider;

/// Une bannière du carrousel d'accueil. Fichier identique dans l'application
/// cliente et dans l'administration, qui s'en sert d'aperçu.
class CarteBanniere extends StatelessWidget {
  final ImageProvider? image;
  final String surTitre;
  final String titre;
  final String badge;
  final String bouton;
  const CarteBanniere(
      {super.key,
      required this.image,
      required this.surTitre,
      required this.titre,
      required this.badge,
      required this.bouton});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: AppColors.surfaceHaute),
            if (image != null) _photo(context, image!),
            const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment(.6, -1),
                      end: Alignment(-.5, 1),
                      colors: [Color(0x1A000000), Color(0xE6000000)],
                      stops: [.1, .95])),
            ),
            if (badge.isNotEmpty)
              Positioned(top: 14, right: 14, child: Etiquette(badge)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (surTitre.isNotEmpty) ...[
                      Text(surTitre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: Color(0xE6FFFFFF))),
                      const SizedBox(height: 3),
                    ],
                    Text(titre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextes.ecran.copyWith(fontSize: 23)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                      decoration: BoxDecoration(
                          color: AppColors.blanc,
                          borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(bouton,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.noir)),
                        ),
                        const SizedBox(width: 6),
                        const Icone(AppIcone.flecheDroite,
                            taille: 15, couleur: AppColors.rouge),
                      ]),
                    ),
                  ]),
            ),
          ]),
        ),
      );

  Widget _photo(BuildContext context, ImageProvider source) =>
      LayoutBuilder(builder: (context, c) {
        // Décodée à la taille affichée, pour ne pas garder l'original en mémoire.
        final largeur =
            (c.maxWidth * MediaQuery.devicePixelRatioOf(context)).round();
        return Image(
            image: ResizeImage.resizeIfNeeded(largeur, null, source),
            width: c.maxWidth,
            height: c.maxHeight,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (context, e, s) => const SizedBox.shrink());
      });
}
