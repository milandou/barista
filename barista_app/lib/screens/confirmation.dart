import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/catalogue_manager.dart';
import '../managers/commandes_manager.dart';
import '../managers/panier_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/code_remise.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'navigation_principale.dart';

String nomPaiement(String id) =>
    CatalogueManager.instance.catalogue?.paiements
        .where((p) => p.id == id)
        .firstOrNull
        ?.nom ??
    id;

/// Commande enregistrée par le serveur : code de remise et récapitulatif.
class ConfirmationScreen extends StatefulWidget {
  final String reference;
  const ConfirmationScreen({super.key, required this.reference});

  @override
  State<ConfirmationScreen> createState() => _ConfirmationScreenState();
}

class _ConfirmationScreenState extends State<ConfirmationScreen>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  bool _lancee = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    // Vidé ici, et non avant : le panier ne disparaît qu'une fois la commande acquise.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => PanierManager.instance.vider());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lancee) return;
    _lancee = true;
    animationsReduites(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: CommandesManager.instance,
        builder: (context, _) {
          final c = CommandesManager.instance.trouver(widget.reference);
          return Scaffold(
            body: c == null
                ? const SizedBox.shrink()
                : SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: ListView(
                            padding: const EdgeInsets.fromLTRB(
                                Dim.marge, 28, Dim.marge, 24),
                            children: [
                              Center(
                                  child: SizedBox(
                                      width: 104,
                                      height: 104,
                                      child: AnimatedBuilder(
                                          animation: _c,
                                          builder: (context, _) => CustomPaint(
                                              painter:
                                                  _Validation(_c.value))))),
                              const SizedBox(height: 22),
                              Semantics(
                                  header: true,
                                  liveRegion: true,
                                  child: const Text('Commande confirmée',
                                      textAlign: TextAlign.center,
                                      style: AppTextes.ecran)),
                              const SizedBox(height: 6),
                              Text(
                                  '${c.reference} · livraison à « ${c.adresse.libelle} »',
                                  textAlign: TextAlign.center,
                                  style: AppTextes.secondaire),
                              const SizedBox(height: 24),
                              Apparition(rang: 4, child: CarteCodeRemise(c)),
                              const SizedBox(height: 14),
                              Apparition(
                                rang: 6,
                                child: Carte(
                                  child: Column(children: [
                                    LigneMontant(
                                        'Articles', '${c.nombreArticles}'),
                                    LigneMontant(
                                        'Livraison',
                                        c.fraisLivraison == 0
                                            ? 'Gratuite'
                                            : fcfa(c.fraisLivraison)),
                                    LigneMontant(
                                        'Paiement', nomPaiement(c.paiement)),
                                    const Divider(
                                        height: 20, color: AppColors.bordure),
                                    LigneMontant('À régler à la réception',
                                        fcfa(c.total),
                                        fort: true),
                                  ]),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const BandeauDemo(
                                  texte:
                                      'Démonstration : cette commande n\'est pas transmise à la boutique.'),
                            ]),
                      ),
                    ),
                  ),
            bottomNavigationBar: BarreBasse(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                BoutonPrincipal('Suivre ma commande', icone: AppIcone.livraison,
                    onPressed: () {
                  final n = Navigator.of(context);
                  NavigationPrincipale.aller(context, 2);
                  ouvrirSuivi(n.context, widget.reference);
                }),
                const SizedBox(height: 4),
                TextButton(
                    onPressed: () => NavigationPrincipale.aller(context, 0),
                    child: const Text('Retour à l\'accueil')),
              ]),
            ),
          );
        },
      );
}

/// Disque qui s'ouvre, puis coche qui se trace.
class _Validation extends CustomPainter {
  final double t;
  const _Validation(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final d = Curves.easeOutBack.transform((t / .5).clamp(0, 1));
    final onde = ((t - .25) / .75).clamp(0.0, 1.0);
    canvas.drawCircle(c, r * (.7 + .5 * onde),
        Paint()..color = AppColors.succes.withAlpha((70 * (1 - onde)).round()));
    canvas.drawCircle(c, r * .74 * d, Paint()..color = AppColors.succes);
    final k = Curves.easeOutCubic.transform(((t - .4) / .45).clamp(0, 1));
    if (k == 0) return;
    final p = Path()
      ..moveTo(c.dx - r * .3, c.dy + r * .02)
      ..lineTo(c.dx - r * .07, c.dy + r * .25)
      ..lineTo(c.dx + r * .33, c.dy - r * .2);
    final m = p.computeMetrics().first;
    canvas.drawPath(
        m.extractPath(0, m.length * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .13
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = AppColors.blanc);
  }

  @override
  bool shouldRepaint(_Validation old) => old.t != t;
}
