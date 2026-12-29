import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/preferences_manager.dart';
import '../theme/app_theme.dart';
import 'visuel_produit.dart';

/// Vrai si le système ou le client demande moins d'animations.
bool animationsReduites(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    PreferencesManager.instance.animationsReduites;

/// Léger enfoncement au toucher.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  const Pressable({super.key, required this.child, this.onTap, this.label});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _appuye = false;

  void _set(bool v) {
    if (mounted && _appuye != v) setState(() => _appuye = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: _appuye && !animationsReduites(context) ? .97 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Apparition en fondu montant, décalée selon [rang].
class Apparition extends StatefulWidget {
  final Widget child;
  final int rang;
  const Apparition({super.key, required this.child, this.rang = 0});

  @override
  State<Apparition> createState() => _ApparitionState();
}

class _ApparitionState extends State<Apparition>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320));
  late final _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _depart;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isCompleted || _c.isAnimating || _depart != null) return;
    if (animationsReduites(context)) {
      _c.value = 1;
    } else {
      _depart = Timer(
          Duration(milliseconds: 45 * widget.rang.clamp(0, 6)), _c.forward);
    }
  }

  @override
  void dispose() {
    _depart?.cancel();
    _a.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _a,
        child: SlideTransition(
            position: Tween(begin: const Offset(0, .05), end: Offset.zero)
                .animate(_a),
            child: widget.child),
      );
}

/// Bloc de chargement avec reflet animé.
class Squelette extends StatefulWidget {
  final double? largeur;
  final double? hauteur;
  final double rayon;
  const Squelette(
      {super.key, this.largeur, this.hauteur, this.rayon = Dim.rayon});

  @override
  State<Squelette> createState() => _SqueletteState();
}

class _SqueletteState extends State<Squelette>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    animationsReduites(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Container(
          width: widget.largeur,
          height: widget.hauteur,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.rayon),
            gradient: LinearGradient(
              begin: Alignment(-2.5 + 4 * _c.value, 0),
              end: Alignment(-1 + 4 * _c.value, 0),
              colors: const [
                AppColors.surface,
                Color(0xFF242424),
                AppColors.surface
              ],
            ),
          ),
        ),
      );
}

/// Marque l'icône panier vers laquelle volent les produits ajoutés.
/// Le dernier affiché gagne : c'est celui de l'écran au premier plan.
class CiblePanier extends StatefulWidget {
  final Widget child;
  const CiblePanier({super.key, required this.child});

  static final List<_CiblePanierState> _cibles = [];

  @override
  State<CiblePanier> createState() => _CiblePanierState();
}

class _CiblePanierState extends State<CiblePanier> {
  @override
  void initState() {
    super.initState();
    CiblePanier._cibles.add(this);
  }

  @override
  void dispose() {
    CiblePanier._cibles.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Fait voler le visuel du produit de [depuis] jusqu'au panier.
void volerVersPanier(BuildContext depuis,
    {required String visuel, String? image}) {
  HapticFeedback.lightImpact();
  if (animationsReduites(depuis) || CiblePanier._cibles.isEmpty) return;
  final overlay = Overlay.maybeOf(depuis, rootOverlay: true);
  final a = depuis.findRenderObject(),
      b = CiblePanier._cibles.last.context.findRenderObject();
  if (overlay == null ||
      a is! RenderBox ||
      b is! RenderBox ||
      !a.hasSize ||
      !b.hasSize) return;
  final de = a.localToGlobal(a.size.center(Offset.zero)),
      vers = b.localToGlobal(b.size.center(Offset.zero));
  late final OverlayEntry entree;
  entree = OverlayEntry(
    builder: (context) => _Vol(
      de: de,
      vers: vers,
      visuel: VisuelProduit(visuel: visuel, image: image),
      fini: () {
        entree.remove();
        entree.dispose();
      },
    ),
  );
  overlay.insert(entree);
}

class _Vol extends StatefulWidget {
  final Offset de;
  final Offset vers;
  final Widget visuel;
  final VoidCallback fini;
  const _Vol(
      {required this.de,
      required this.vers,
      required this.visuel,
      required this.fini});

  @override
  State<_Vol> createState() => _VolState();
}

class _VolState extends State<_Vol> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.fini();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          child: widget.visuel,
          builder: (context, child) {
            final t = Curves.easeInOutCubic.transform(_c.value);
            final milieu =
                Offset((widget.de.dx + widget.vers.dx) / 2, widget.de.dy - 90);
            final p = widget.de * ((1 - t) * (1 - t)) +
                milieu * (2 * t * (1 - t)) +
                widget.vers * (t * t);
            final taille = 92 - 66 * t;
            return Stack(children: [
              Positioned(
                left: p.dx - taille / 2,
                top: p.dy - taille / 2,
                width: taille,
                height: taille,
                child: Opacity(opacity: t < .8 ? 1 : (1 - t) * 5, child: child),
              ),
            ]);
          },
        ),
      );
}

/// Petit rebond quand [valeur] augmente (pastille du panier).
class Rebond extends StatefulWidget {
  final int valeur;
  final Widget child;
  const Rebond({super.key, required this.valeur, required this.child});

  @override
  State<Rebond> createState() => _RebondState();
}

class _RebondState extends State<Rebond> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 360), value: 1);

  @override
  void didUpdateWidget(Rebond old) {
    super.didUpdateWidget(old);
    if (widget.valeur > old.valeur && !animationsReduites(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: TweenSequence([
          TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.18), weight: 40),
          TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.0), weight: 60),
        ]).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut)),
        child: widget.child,
      );
}
