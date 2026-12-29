import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../models/banniere.dart';
import '../models/produit.dart';
import 'carte_banniere.dart';
import 'communs.dart';

/// La bannière telle que le client la verra. Les textes laissés vides y
/// prennent la même valeur automatique que dans l'application cliente.
class ApercuBanniere extends StatelessWidget {
  final Banniere banniere;

  /// Nécessaires aux textes automatiques du Happy Hour.
  final Reglages? reglages;

  /// Image choisie, pas encore envoyée.
  final ImageProvider? nouvelleImage;
  const ApercuBanniere(
      {super.key,
      required this.banniere,
      required this.reglages,
      this.nouvelleImage});

  @override
  Widget build(BuildContext context) {
    final b = banniere, r = reglages;
    final happy = b.lien == LienBanniere.happyHour && r != null;
    var badge = b.badge;
    if (badge.isEmpty && happy) badge = '-${r.remise} %';
    if (badge.isEmpty && b.lien == LienBanniere.produit) {
      final p = CatalogueManager.instance.trouver(b.lienId);
      if (p != null) badge = fcfa(p.prixAffiche);
    }
    return SizedBox(
      height: hauteurBanniere(context),
      child: CarteBanniere(
          image: nouvelleImage ??
              (b.image == null ? null : imageBanniere(b.image!)),
          surTitre: b.surTitre.isEmpty && happy
              ? 'Tous les jours, de ${r.debut} h à ${r.fin} h'
              : b.surTitre,
          titre: b.titre.isEmpty ? 'Titre de la bannière' : b.titre,
          badge: badge,
          bouton: b.bouton.isNotEmpty
              ? b.bouton
              : happy
                  ? 'Voir les boissons'
                  : 'Découvrir'),
    );
  }
}
