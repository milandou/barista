import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import 'communs.dart';
import 'icone.dart';

/// Demande une photo (galerie ou appareil). [cote] limite sa taille : réduite
/// sur le téléphone, elle part vite même en 3G. Renvoie `null` si abandon ;
/// [retirer] ajoute l'action correspondante.
Future<Uint8List?> choisirPhoto(BuildContext context,
    {double cote = 1200, VoidCallback? retirer}) async {
  FocusScope.of(context).unfocus();
  final choix = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (cle, icone, texte) in [
          ('galerie', AppIcone.grille, 'Choisir dans la galerie'),
          ('camera', AppIcone.photo, 'Prendre une photo'),
          if (retirer != null)
            ('retirer', AppIcone.corbeille, 'Retirer la photo'),
        ])
          ListTile(
              minTileHeight: 56,
              contentPadding: const EdgeInsets.symmetric(horizontal: Dim.marge),
              leading: Icone(icone),
              title: Text(texte, style: AppTextes.sousTitre),
              onTap: () => Navigator.pop(context, cle)),
        const SizedBox(height: 12),
      ]),
    ),
  );
  if (choix == null) return null;
  if (choix == 'retirer') {
    retirer?.call();
    return null;
  }
  try {
    final x = await ImagePicker().pickImage(
        source: choix == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: cote,
        maxHeight: cote,
        imageQuality: 85,
        requestFullMetadata: false);
    return await x?.readAsBytes();
  } on PlatformException {
    if (context.mounted) {
      afficherMessage(context,
          'Accès refusé. Autorisez les photos dans les réglages du téléphone.',
          icone: AppIcone.alerte, couleur: AppColors.rougeVif);
    }
    return null;
  }
}
