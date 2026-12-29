import 'package:flutter/material.dart';

import 'illustration.dart';

/// Visuel d'un produit : photo (asset ou URL) si elle existe, sinon
/// illustration. Une photo en échec retombe aussi sur l'illustration.
class VisuelProduit extends StatelessWidget {
  final String visuel;
  final String? image;
  const VisuelProduit({super.key, required this.visuel, this.image});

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
    final h = c.maxHeight.isFinite
        ? (c.maxHeight * MediaQuery.devicePixelRatioOf(context)).round()
        : null;
    if (source.startsWith('https://') || source.startsWith('http://')) {
      return Image.network(source,
          fit: BoxFit.contain,
          cacheHeight: h,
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
          padding: marge,
          child: SizedBox.expand(
              child: VisuelProduit(visuel: visuel, image: image))),
    );
  }
}
