import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Illustrations vectorielles des produits sans photo.
/// Dessinées dans un repère de 200 × 220, produit posé en y = 200.
class IllustrationProduit extends CustomPainter {
  final String visuel;
  const IllustrationProduit(this.visuel);

  static const _verre = Color(0x40FFFFFF);
  static const _cafe = Color(0xFF2B1409);
  static const _creme = Color(0xFFC98B4E);
  static const _lait = Color(0xFFF4E6D3);

  /// Teinte du halo derrière le produit.
  static Color halo(String visuel) => switch (visuel) {
        'iced_latte' => const Color(0xFF4A3524),
        'cold_brew' => const Color(0xFF3A2A1E),
        'gobelet' || 'duo_frozen' => const Color(0xFF0F3A3D),
        'mocha' => const Color(0xFF4A2418),
        'croissant' || 'cookie' || 'pack_matin' => const Color(0xFF4A3218),
        _ => const Color(0xFF46281A),
      };

  @override
  void paint(Canvas canvas, Size size) {
    final e = math.min(size.width / 200, size.height / 220);
    canvas.save();
    canvas.translate((size.width - 200 * e) / 2, (size.height - 220 * e) / 2);
    canvas.scale(e);
    switch (visuel) {
      case 'espresso':
        _ombre(canvas, 100, 62);
        _anse(canvas, 146, 142, 17, 20, const Color(0x66FFFFFF));
        _verreBoisson(canvas,
            haut: 98,
            bas: 78,
            y1: 100,
            y2: 196,
            niveau: 116,
            fond: 10,
            couches: const [
              _creme,
              Color(0xFF9A5A2A),
              _cafe,
              Color(0xFF1A0B05)
            ],
            arrets: const [0, .16, .3, 1],
            surface: const Color(0xFFD9A066));
        _vapeur(canvas, 88);
      case 'macchiato':
        _ombre(canvas, 100, 60);
        _verreBoisson(canvas,
            haut: 94,
            bas: 74,
            y1: 92,
            y2: 196,
            niveau: 106,
            fond: 10,
            couches: const [_lait, Color(0xFFE9CDA8), Color(0xFF8A4B22), _cafe],
            arrets: const [0, .2, .34, .62],
            surface: const Color(0xFFF8EEDF));
        _tache(canvas, 106, 34);
        _vapeur(canvas, 80);
      case 'cappuccino':
        _tasse(canvas, 100, 200, 1);
        _vapeur(canvas, 74);
      case 'latte':
        _ombre(canvas, 100, 56);
        _verreBoisson(canvas,
            haut: 92,
            bas: 66,
            y1: 34,
            y2: 196,
            niveau: 48,
            fond: 9,
            couches: const [
              Color(0xFFFBF3E8),
              Color(0xFFF1DFC8),
              Color(0xFFC08A58),
              Color(0xFFD9B48C),
              Color(0xFFEAD3B5)
            ],
            arrets: const [0, .15, .3, .62, 1],
            surface: const Color(0xFFFCF6EC));
        _coeurLait(canvas, 48);
      case 'mocha':
        _ombre(canvas, 100, 56);
        _verreBoisson(canvas,
            haut: 92,
            bas: 66,
            y1: 62,
            y2: 196,
            niveau: 70,
            fond: 9,
            couches: const [
              Color(0xFF9C6A44),
              Color(0xFF6B3A20),
              Color(0xFF3E1C0E),
              Color(0xFF1F0C06)
            ],
            arrets: const [0, .3, .65, 1],
            surface: const Color(0xFFB88155));
        _chantilly(canvas, 68);
      case 'iced_latte':
        _ombre(canvas, 100, 56);
        _paille(canvas);
        _verreBoisson(canvas,
            haut: 94,
            bas: 68,
            y1: 40,
            y2: 196,
            niveau: 58,
            fond: 9,
            couches: const [
              Color(0xFF5A2C14),
              Color(0xFF9A6236),
              Color(0xFFD9B58D),
              Color(0xFFF1E1CC)
            ],
            arrets: const [0, .32, .6, 1],
            surface: const Color(0xFF8A5530),
            glacons: true);
      case 'cold_brew':
        _bouteille(canvas);
      case 'croissant':
        _ombre(canvas, 100, 78);
        _croissant(canvas, 100, 142, 1);
      case 'cookie':
        _ombre(canvas, 100, 66);
        _cookie(canvas, 122, 122, 46, 5);
        _cookie(canvas, 86, 140, 56, 2);
      case 'pack_matin':
        _croissant(canvas, 128, 92, .62);
        _croissant(canvas, 74, 104, .62);
        _tasse(canvas, 62, 200, .62);
        _tasse(canvas, 138, 200, .62);
      default:
        _gobelet(canvas);
    }
    canvas.restore();
  }

  void _ombre(Canvas c, double cx, double l, [double y = 200]) => c.drawOval(
        Rect.fromCenter(center: Offset(cx, y), width: l * 2, height: l * .22),
        Paint()
          ..color = const Color(0xB3000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );

  Path _corps(double haut, double bas, double y1, double y2, double e) => Path()
    ..moveTo(100 - haut / 2, y1)
    ..lineTo(100 - bas / 2, y2 - 6)
    ..quadraticBezierTo(100, y2 + e * 1.6, 100 + bas / 2, y2 - 6)
    ..lineTo(100 + haut / 2, y1)
    ..close();

  static const _cylindre = LinearGradient(
    colors: [
      Color(0x73000000),
      Color(0x1A000000),
      Color(0x3DFFFFFF),
      Color(0x00FFFFFF),
      Color(0x00000000),
      Color(0x73000000)
    ],
    stops: [0, .13, .24, .36, .7, 1],
  );

  void _verreBoisson(
    Canvas c, {
    required double haut,
    required double bas,
    required double y1,
    required double y2,
    required double niveau,
    required double fond,
    required List<Color> couches,
    required List<double> arrets,
    required Color surface,
    bool glacons = false,
  }) {
    final verre = _corps(haut, bas, y1, y2, 6);
    final cadre = Rect.fromLTRB(100 - haut / 2, y1, 100 + haut / 2, y2);
    double largeur(double y) => haut + (bas - haut) * (y - y1) / (y2 - y1);
    // Paroi
    c.drawPath(verre, Paint()..color = const Color(0x1FFFFFFF));
    c.save();
    c.clipPath(verre);
    // Boisson, posée sur un fond de verre épais
    final l1 = largeur(niveau) - 7, l2 = largeur(y2 - fond) - 7;
    final liquide = Path()
      ..moveTo(100 - l1 / 2, niveau)
      ..lineTo(100 - l2 / 2, y2 - fond)
      ..quadraticBezierTo(100, y2 - fond + 9, 100 + l2 / 2, y2 - fond)
      ..lineTo(100 + l1 / 2, niveau)
      ..close();
    c.drawPath(
      liquide,
      Paint()
        ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: couches,
                stops: arrets)
            .createShader(Rect.fromLTRB(0, niveau, 200, y2)),
    );
    c.drawOval(
        Rect.fromCenter(center: Offset(100, niveau), width: l1, height: 12),
        Paint()..color = surface);
    if (glacons) {
      c.save();
      c.clipPath(
          Path()..addRect(Rect.fromLTRB(0, niveau - 12, 200, y2 - fond)));
      for (final (x, y, a, t) in const [
        (78.0, 62.0, -.25, 27.0),
        (114.0, 60.0, .3, 29.0),
        (95.0, 92.0, .12, 27.0),
        (122.0, 100.0, -.35, 23.0),
        (74.0, 118.0, .4, 23.0)
      ]) {
        c.save();
        c.translate(x, y);
        c.rotate(a);
        final r = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: t, height: t),
            const Radius.circular(5));
        c.drawRRect(
            r,
            Paint()
              ..shader = const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0x99FFFFFF), Color(0x26FFFFFF)])
                  .createShader(r.outerRect));
        c.drawRRect(
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = const Color(0x80FFFFFF));
        c.restore();
      }
      c.restore();
    }
    c.drawRect(
        cadre.inflate(4), Paint()..shader = _cylindre.createShader(cadre));
    // Reflet vertical
    c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(100 - haut / 2 + 13, y1 + 12, 5, (y2 - y1) * .62),
          const Radius.circular(3)),
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    c.restore();
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = _verre;
    c.drawPath(verre, trait);
    c.drawOval(
        Rect.fromCenter(center: Offset(100, y1), width: haut, height: 13),
        trait..color = const Color(0x99FFFFFF));
  }

  void _anse(Canvas c, double x, double y, double rx, double ry, Color couleur,
          [double ep = 7]) =>
      c.drawArc(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        -math.pi / 2,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ep
          ..strokeCap = StrokeCap.round
          ..color = couleur,
      );

  void _vapeur(Canvas c, double y) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x29FFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (final x in const [82.0, 102.0, 121.0]) {
      c.drawPath(
          Path()
            ..moveTo(x, y)
            ..cubicTo(x - 11, y - 16, x + 11, y - 30, x, y - 48),
          p);
    }
  }

  /// Tasse en céramique sur soucoupe : ([cx], [bas]) est le point de pose.
  void _tasse(Canvas c, double cx, double bas, double e) {
    c.save();
    c.translate(cx, bas);
    c.scale(e);
    c.translate(-100, -200);
    _ombre(c, 100, 84, 202);
    // Soucoupe
    final sou =
        Rect.fromCenter(center: const Offset(100, 189), width: 160, height: 25);
    c.drawOval(sou.shift(const Offset(0, 4)),
        Paint()..color = const Color(0xFF9C948A));
    c.drawOval(
        sou,
        Paint()
          ..shader = const LinearGradient(
              colors: [Color(0xFFCFC7BC), Color(0xFFFFFFFF), Color(0xFFBDB4A8)],
              stops: [0, .35, 1]).createShader(sou));
    c.drawOval(
        Rect.fromCenter(center: const Offset(100, 187), width: 84, height: 11),
        Paint()..color = const Color(0x40000000));
    _anse(c, 153, 128, 18, 20, const Color(0xFFD8D0C5), 9);
    // Corps
    const r = Rect.fromLTRB(42, 96, 158, 188);
    final corps = Path()
      ..moveTo(42, 98)
      ..cubicTo(44, 150, 62, 186, 82, 187)
      ..lineTo(118, 187)
      ..cubicTo(138, 186, 156, 150, 158, 98)
      ..close();
    c.drawPath(
        corps,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFFB9B0A4),
            Color(0xFFFFFFFF),
            Color(0xFFF3EEE7),
            Color(0xFFA89F93)
          ], stops: [
            0,
            .28,
            .6,
            1
          ]).createShader(r));
    // Filet rouge BARISTA
    c.save();
    c.clipPath(corps);
    c.drawPath(
        Path()
          ..moveTo(38, 124)
          ..quadraticBezierTo(100, 142, 162, 124),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = AppColors.rouge);
    c.restore();
    c.drawOval(
        Rect.fromCenter(center: const Offset(100, 98), width: 116, height: 29),
        Paint()..color = const Color(0xFFFFFFFF));
    final mousse =
        Rect.fromCenter(center: const Offset(100, 99), width: 105, height: 23);
    c.drawOval(
        mousse,
        Paint()
          ..shader = const RadialGradient(
              colors: [Color(0xFFFFF7EA), Color(0xFFF0D6B2), Color(0xFFB5743F)],
              stops: [0, .62, 1]).createShader(mousse));
    // Cacao
    final alea = math.Random(7);
    for (var i = 0; i < 46; i++) {
      final a = alea.nextDouble() * 2 * math.pi,
          d = math.sqrt(alea.nextDouble());
      c.drawCircle(
          Offset(100 + math.cos(a) * d * 36, 98 + math.sin(a) * d * 7),
          .6 + alea.nextDouble() * .7,
          Paint()..color = const Color(0xB35A2C14));
    }
    c.restore();
  }

  void _tache(Canvas c, double y, double l) => c.drawOval(
        Rect.fromCenter(center: Offset(100, y), width: l, height: 5),
        Paint()
          ..color = const Color(0x66A8652F)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );

  void _coeurLait(Canvas c, double y) {
    c.drawOval(Rect.fromCenter(center: Offset(100, y), width: 66, height: 8),
        Paint()..color = const Color(0xFFC98B4E));
    c.drawPath(
        Path()
          ..moveTo(100, y + 3.6)
          ..cubicTo(78, y + 1, 80, y - 4, 92, y - 3)
          ..quadraticBezierTo(98, y - 3, 100, y - 1)
          ..quadraticBezierTo(102, y - 3, 108, y - 3)
          ..cubicTo(120, y - 4, 122, y + 1, 100, y + 3.6),
        Paint()..color = const Color(0xFFFFF7EA));
  }

  void _chantilly(Canvas c, double y) {
    for (final (dy, l, h) in const [
      (0.0, 86.0, 26.0),
      (-15.0, 66.0, 24.0),
      (-29.0, 44.0, 21.0),
      (-42.0, 22.0, 18.0)
    ]) {
      final r =
          Rect.fromCenter(center: Offset(100, y + dy), width: l, height: h);
      c.drawOval(r.shift(const Offset(0, 2.5)),
          Paint()..color = const Color(0x59603820));
      c.drawOval(
          r,
          Paint()
            ..shader = const RadialGradient(
                center: Alignment(-.35, -.5),
                radius: .95,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFF6E8D6),
                  Color(0xFFCDB091)
                ],
                stops: [
                  0,
                  .55,
                  1
                ]).createShader(r));
    }
    final sauce = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF3E1C0E);
    c.drawPath(
        Path()
          ..moveTo(94, y - 45)
          ..quadraticBezierTo(116, y - 38, 84, y - 29)
          ..quadraticBezierTo(74, y - 22, 118, y - 18)
          ..quadraticBezierTo(136, y - 10, 72, y - 4),
        sauce);
  }

  void _paille(Canvas c) {
    c.save();
    c.translate(122, 66);
    c.rotate(.2);
    final r =
        Rect.fromCenter(center: const Offset(0, -14), width: 8, height: 84);
    c.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(3)),
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFF8E1B1B),
            Color(0xFFFF5A4D),
            Color(0xFF9E2020)
          ]).createShader(r));
    c.restore();
  }

  void _texte(Canvas c, String t, double y, double taille, Color couleur,
      {double espace = 0, double cx = 100}) {
    final p = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: taille,
              letterSpacing: espace,
              color: couleur)),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(c, Offset(cx - p.width / 2 + espace / 2, y));
    p.dispose();
  }

  void _bouteille(Canvas c) {
    _ombre(c, 100, 46);
    const r = Rect.fromLTRB(62, 20, 138, 200);
    final b = Path()
      ..moveTo(86, 32)
      ..lineTo(86, 58)
      ..cubicTo(86, 76, 62, 78, 62, 104)
      ..lineTo(62, 190)
      ..quadraticBezierTo(62, 200, 74, 200)
      ..lineTo(126, 200)
      ..quadraticBezierTo(138, 200, 138, 190)
      ..lineTo(138, 104)
      ..cubicTo(138, 78, 114, 76, 114, 58)
      ..lineTo(114, 32)
      ..close();
    c.drawPath(
        b,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6B3A1C), Color(0xFF2E1408), Color(0xFF1A0A04)],
              stops: [0, .4, 1]).createShader(r));
    c.save();
    c.clipPath(b);
    const e = Rect.fromLTRB(62, 112, 138, 178);
    c.drawRect(e, Paint()..color = AppColors.creme);
    c.drawRect(const Rect.fromLTRB(62, 112, 138, 119),
        Paint()..color = AppColors.rouge);
    _texte(c, 'COLD', 124, 17, const Color(0xFF1E0D06), espace: 1);
    _texte(c, 'BREW', 141, 17, const Color(0xFF1E0D06), espace: 1);
    _texte(c, 'BARISTA', 163, 7.5, AppColors.rouge, espace: 1.6);
    c.drawRect(r, Paint()..shader = _cylindre.createShader(r));
    c.restore();
    c.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(70, 100, 4.5, 88), const Radius.circular(3)),
        Paint()
          ..color = const Color(0x59FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2));
    const bouchon = Rect.fromLTRB(82, 16, 118, 38);
    c.drawRRect(
        RRect.fromRectAndRadius(bouchon, const Radius.circular(4)),
        Paint()
          ..shader = const LinearGradient(
              colors: [Color(0xFF7A1616), Color(0xFFE04338), Color(0xFF8E1B1B)],
              stops: [0, .35, 1]).createShader(bouchon));
  }

  void _gobelet(Canvas c) {
    _ombre(c, 100, 54);
    const r = Rect.fromLTRB(48, 44, 152, 200);
    final corps = _corps(98, 72, 48, 199, 5);
    c.drawPath(corps, Paint()..color = const Color(0xFFF5EFE7));
    c.save();
    c.clipPath(corps);
    final manchon = Path()
      ..moveTo(40, 92)
      ..quadraticBezierTo(100, 101, 160, 92)
      ..lineTo(160, 160)
      ..quadraticBezierTo(100, 169, 40, 160)
      ..close();
    c.drawPath(manchon, Paint()..color = AppColors.rouge);
    _texte(c, 'BARISTA', 121, 15.5, AppColors.blanc, espace: .8);
    c.drawRect(r, Paint()..shader = _cylindre.createShader(r));
    c.restore();
    // Couvercle
    const l1 = Rect.fromLTRB(46, 38, 154, 53),
        l2 = Rect.fromLTRB(55, 24, 145, 41);
    const noir = LinearGradient(colors: [
      Color(0xFF0E0E0E),
      Color(0xFF5A5A5A),
      Color(0xFF2A2A2A),
      Color(0xFF101010)
    ], stops: [
      0,
      .26,
      .5,
      1
    ]);
    c.drawRRect(RRect.fromRectAndRadius(l2, const Radius.circular(6)),
        Paint()..shader = noir.createShader(l2));
    c.drawRRect(RRect.fromRectAndRadius(l1, const Radius.circular(6)),
        Paint()..shader = noir.createShader(l1));
  }

  void _croissant(Canvas c, double cx, double cy, double e) {
    c.save();
    c.translate(cx, cy);
    c.scale(e);
    c.rotate(-.12);
    // Sept segments qui se recouvrent le long d'un arc, des pointes vers le centre.
    for (final (deg, l, h) in const [
      (-78.0, 24.0, 20.0),
      (78.0, 24.0, 20.0),
      (-54.0, 34.0, 36.0),
      (54.0, 34.0, 36.0),
      (-27.0, 42.0, 52.0),
      (27.0, 42.0, 52.0),
      (0.0, 46.0, 62.0)
    ]) {
      final a = deg * math.pi / 180;
      final x = math.sin(a) * 66, y = 46 - math.cos(a) * 58;
      c.save();
      c.translate(x, y);
      c.rotate(a);
      final r = Rect.fromCenter(center: Offset.zero, width: l, height: h);
      final f = RRect.fromRectAndRadius(r, Radius.elliptical(l * .42, h * .3));
      c.drawRRect(
          f.shift(const Offset(0, 3)),
          Paint()
            ..color = const Color(0x803A1A06)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      c.drawRRect(
          f,
          Paint()
            ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFF7CB7E),
                  Color(0xFFDD9440),
                  Color(0xFFA85A1C)
                ],
                stops: [
                  0,
                  .5,
                  1
                ]).createShader(r));
      c.save();
      c.clipRRect(f);
      final strie = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x669A4F16);
      for (var i = -1; i <= 1; i++) {
        c.drawPath(
            Path()
              ..moveTo(i * l * .26, -h / 2)
              ..quadraticBezierTo(i * l * .42, 0, i * l * .26, h / 2),
            strie);
      }
      c.drawOval(
          Rect.fromCenter(
              center: Offset(-l * .08, -h * .26),
              width: l * .5,
              height: h * .2),
          Paint()
            ..color = const Color(0x73FFF0CC)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      c.restore();
      c.restore();
    }
    c.restore();
  }

  void _cookie(Canvas c, double cx, double cy, double r, int graine) {
    final alea = math.Random(graine);
    final p = Path();
    const n = 14;
    final pts = [
      for (var i = 0; i < n; i++)
        Offset.fromDirection(
                i * 2 * math.pi / n, r * (.95 + alea.nextDouble() * .08)) +
            Offset(cx, cy)
    ];
    for (var i = 0; i < n; i++) {
      final a = pts[i], b = pts[(i + 1) % n], m = (a + b) / 2;
      i == 0 ? p.moveTo(m.dx, m.dy) : null;
      final s = pts[(i + 2) % n], m2 = (b + s) / 2;
      p.quadraticBezierTo(b.dx, b.dy, m2.dx, m2.dy);
    }
    p.close();
    c.drawPath(
        p.shift(const Offset(2, 5)),
        Paint()
          ..color = const Color(0xB3240F04)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawPath(
        p,
        Paint()
          ..shader = const RadialGradient(
              center: Alignment(-.35, -.45),
              radius: 1,
              colors: [
                Color(0xFFEDBB78),
                Color(0xFFCB8740),
                Color(0xFF8E5220)
              ],
              stops: [
                0,
                .55,
                1
              ]).createShader(
              Rect.fromCircle(center: Offset(cx, cy), radius: r)));
    for (final (d, a, t) in const [
      (.15, .4, 8.0),
      (.55, 1.2, 9.0),
      (.6, 2.5, 7.5),
      (.5, 3.7, 9.0),
      (.62, 4.8, 8.0),
      (.66, 5.8, 7.0),
      (.28, 2.9, 6.0)
    ]) {
      final o = Offset.fromDirection(a + graine, d * r) + Offset(cx, cy);
      final m = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset.zero, width: t * r / 50, height: t * .82 * r / 50),
          const Radius.circular(3));
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(a * 2);
      c.drawRRect(m.inflate(1.4), Paint()..color = const Color(0x59713C12));
      c.drawRRect(m, Paint()..color = const Color(0xFF35180B));
      c.drawCircle(Offset(-t * .15, -t * .15), 1.1,
          Paint()..color = const Color(0x80FFFFFF));
      c.restore();
    }
    // Noix de pécan
    for (final (d, a) in const [(.38, 5.2), (.72, .3)]) {
      final o = Offset.fromDirection(a + graine, d * r) + Offset(cx, cy);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(a);
      c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * .3, height: r * .17),
          Paint()..color = const Color(0xFF7A4218));
      c.drawLine(
          Offset(-r * .11, 0),
          Offset(r * .11, 0),
          Paint()
            ..color = const Color(0xFFB87A3E)
            ..strokeWidth = 1.4);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(IllustrationProduit oldDelegate) =>
      oldDelegate.visuel != visuel;
}
