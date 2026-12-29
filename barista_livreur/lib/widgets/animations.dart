import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Vrai si le système demande moins d'animations.
bool animationsReduites(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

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
