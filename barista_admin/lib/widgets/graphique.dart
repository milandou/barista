import 'package:flutter/material.dart';

import '../models/tableau.dart';
import '../theme/app_theme.dart';
import 'animations.dart';
import 'communs.dart';

/// Encaissé sur sept jours. Toucher un jour affiche son détail au-dessus ;
/// aujourd'hui est sélectionné au départ.
class GraphiqueSemaine extends StatefulWidget {
  final List<Jour> jours;
  const GraphiqueSemaine(this.jours, {super.key});

  @override
  State<GraphiqueSemaine> createState() => _GraphiqueSemaineState();
}

class _GraphiqueSemaineState extends State<GraphiqueSemaine> {
  static const _noms = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  static const _hauteur = 120.0;
  int? _choix;

  @override
  Widget build(BuildContext context) {
    final jours = widget.jours;
    final choix = _choix ?? jours.length - 1;
    final j = jours[choix];
    final max = jours.fold(0, (m, x) => x.encaisse > m ? x.encaisse : m);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(choix == jours.length - 1 ? 'Aujourd\'hui' : dateCourte(j.date),
          style: AppTextes.legende),
      const SizedBox(height: 2),
      Text(fcfa(j.encaisse), style: AppTextes.titre),
      Text(
          '${pluriel(j.livrees, 'livraison')} · ${pluriel(j.commandes, 'commande')} reçue${j.commandes > 1 ? 's' : ''}',
          style: AppTextes.secondaire),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, x) in jours.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == choix,
              label:
                  '${dateCourte(x.date)}, ${fcfa(x.encaisse)}, ${pluriel(x.livrees, 'livraison')}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _choix = i),
                child: Column(children: [
                  Container(
                    height: _hauteur,
                    alignment: Alignment.bottomCenter,
                    decoration: const BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: AppColors.bordure))),
                    child: AnimatedContainer(
                      duration: animationsReduites(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      width: 22,
                      // Un petit montant reste visible ; zéro ne dessine rien.
                      height: x.encaisse == 0
                          ? 0
                          : 4 + (_hauteur - 5) * x.encaisse / max,
                      decoration: BoxDecoration(
                          color: i == choix
                              ? AppColors.rougeVif
                              : const Color(0xFF7A302A),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_noms[x.date.weekday - 1],
                          style: AppTextes.legende.copyWith(
                              fontWeight: i == choix
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: i == choix ? AppColors.blanc : null))),
                  const SizedBox(height: 4),
                ]),
              ),
            ),
          ),
      ]),
    ]);
  }
}
