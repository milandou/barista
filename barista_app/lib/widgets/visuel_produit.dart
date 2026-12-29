import 'package:flutter/material.dart';

import 'illustration.dart';

/// Visuel d'un produit : photo (asset ou URL) si elle existe, sinon
/// illustration. Une photo en échec retombe aussi sur l'illustration.
class VisuelProduit extends StatelessWidget {
  final String visuel;
  final String? image;
  const VisuelProduit({super.key, required this.visuel, this.image});

  /// Photo envoyée par la boutique : elle a son propre décor et remplit le
  /// cadre. Les visuels fournis avec l'application sont détourés.
  static bool estPhoto(String? source) =>
      source != null &&
      (source.startsWith('https://') || source.startsWith('http://'));

  static const _photosDuo = [
    'assets/images/produits/frozen_coffee.webp',
    'assets/images/produits/frozen_tea.webp'
  ];

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(builder: (context, c) {
        final dessin = CustomPaint(
            painter: IllustrationProduit(visuel), size: Size.infinite);
        if (image == null && visuel == 'duo_frozen') {
          return Row(children: [
            for (final p in _photosDuo)
              Expanded(child: _photo(context, p, c, dessin)),
          ]);
        }
        return image == null ? dessin : _photo(context, image!, c, dessin);
      }),
    );
  }

  Widget _photo(
      BuildContext context, String source, BoxConstraints c, Widget repli) {
    // Décodage à la taille affichée : l'original de 9 Mpx occupait ~38 Mo.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final h = c.maxHeight.isFinite ? (c.maxHeight * dpr).round() : null;
    if (estPhoto(source)) {
      // Plein cadre : dans une zone large, c'est la largeur qui commande.
      final cote = c.biggest.isFinite
          ? (c.biggest.longestSide * dpr).round()
          : null;
      return Image.network(source,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheHeight: cote,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: (context, e, s) => repli);
    }
    return Image.asset(source,
        fit: BoxFit.contain,
        cacheHeight: h,
        excludeFromSemantics: true,
        errorBuilder: (context, e, s) => repli);
  }
}

/// Vitrine : le produit éclairé sur un fond teinté, avec une marge interne.
class Vitrine extends StatelessWidget {
  final String visuel;
  final String? image;
  final EdgeInsets marge;
  final double rayon;
  const Vitrine(
      {super.key,
      required this.visuel,
      this.image,
      this.marge = const EdgeInsets.all(8),
      this.rayon = 0});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(rayon),
        gradient: RadialGradient(
            center: const Alignment(0, -.05),
            radius: .85,
            colors: [
              IllustrationProduit.halo(visuel),
              const Color(0xFF191412)
            ]),
      ),
      child: Padding(
          padding: VisuelProduit.estPhoto(image) ? EdgeInsets.zero : marge,
          child: SizedBox.expand(
              child: VisuelProduit(visuel: visuel, image: image))),
    );
  }
}
