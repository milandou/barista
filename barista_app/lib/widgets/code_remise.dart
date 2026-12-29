import 'package:flutter/material.dart';

import '../models/commande.dart';
import '../theme/app_theme.dart';
import 'communs.dart';
import 'icone.dart';

/// Code PIN de remise, fourni par le serveur. Jamais calculé ici.
class CarteCodeRemise extends StatelessWidget {
  final Commande commande;
  const CarteCodeRemise(this.commande, {super.key});

  @override
  Widget build(BuildContext context) {
    final pin = commande.pin;
    if (commande.statut == StatutCommande.annulee) {
      return const SizedBox.shrink();
    }
    if (pin == null) {
      return Carte(
        couleur: AppColors.succesFond,
        bordure: AppColors.succes.withAlpha(70),
        child: Row(children: [
          const Icone(AppIcone.bouclier, taille: 26, couleur: AppColors.succes),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Remise confirmée par code',
                  style: AppTextes.sousTitre),
              const SizedBox(height: 2),
              Text('Le code a été utilisé et n\'est plus valable.',
                  style: AppTextes.secondaire
                      .copyWith(color: const Color(0xFFBFD8C3))),
            ]),
          ),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4A1212), Color(0xFF1C0D0D)]),
        border: Border.all(color: AppColors.rouge),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icone(AppIcone.bouclier, taille: 20, couleur: AppColors.creme),
          const SizedBox(width: 8),
          Flexible(
              child: Text('Votre code de remise',
                  style: AppTextes.sousTitre.copyWith(color: AppColors.creme))),
        ]),
        const SizedBox(height: 16),
        Semantics(
          label: 'Code de remise : ${pin.split('').join(' ')}',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              for (final (i, c) in pin.split('').indexed)
                Container(
                  width: 42,
                  height: 54,
                  margin: EdgeInsets.only(left: i == 0 ? 0 : (i == 3 ? 16 : 6)),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: AppColors.blanc,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(c,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                          fontSize: 28,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: AppColors.noir)),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
            'Donnez ce code au livreur quand vous recevez votre commande, pas avant. Il confirme la livraison et ne sert qu\'une fois.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, height: 1.45, color: Color(0xFFE8D9D4))),
      ]),
    );
  }
}
