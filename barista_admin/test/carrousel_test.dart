import 'dart:io';

import 'package:barista_admin/screens/carrousel.dart';
import 'package:barista_admin/screens/edition_banniere.dart';
import 'package:barista_admin/widgets/carte_banniere.dart';
import 'package:barista_admin/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'outils.dart';

Future<void> ouvrir(WidgetTester t) async {
  await demarrer(t);
  await connecter(t);
  await onglet(t, 'Réglages');
  await toucher(t, find.text('Carrousel d\'accueil'));
}

CarteBanniere apercu(WidgetTester t) =>
    t.widget<CarteBanniere>(find.byType(CarteBanniere).first);

void main() {
  testWidgets('L\'aperçu remplit les textes vides comme chez le client',
      (t) async {
    await ouvrir(t);
    // Prix du produit, remise de 15 % déduite.
    expect(find.text(fcfa(3230)), findsOneWidget);
    expect(find.text('-20 %'), findsOneWidget);
    expect(find.text('Tous les jours, de 15 h à 17 h'), findsOneWidget);
    expect(find.text('Visible'), findsNWidgets(2));
    await fermer(t);
  });

  testWidgets('Changer l\'image et les textes d\'une bannière', (t) async {
    final octets = File('assets/images/logo_barista.png').readAsBytesSync();
    ImagePickerPlatform.instance = FausseGalerie(octets);
    await ouvrir(t);
    await toucher(t, find.text('Ouvre : Cappuccino'));
    await toucher(t, find.text('Changer l\'image'));
    await toucher(t, find.text('Choisir dans la galerie'));
    expect(apercu(t).image, isA<MemoryImage>());
    await t.enterText(champ('Titre'), 'La douceur du matin');
    await t.enterText(champ('Étiquette rouge'), 'Offre');
    await attendre(t);
    // L'aperçu suit la saisie, avant tout enregistrement.
    expect(apercu(t).titre, 'La douceur du matin');
    expect(apercu(t).badge, 'Offre');
    expect(serveur.bannieres.first['titre'], startsWith('Nouveau'));
    await toucher(t, find.text('Enregistrer'));
    expect(serveur.dernier('PUT', '/admin/bannieres/b1'), {
      'sur_titre': '',
      'titre': 'La douceur du matin',
      'badge': 'Offre',
      'bouton': '',
      'lien_type': 'produit',
      'lien_id': 'cappuccino',
      'actif': true
    });
    expect(serveur.photo, octets);
    expect(find.byType(EditionBanniereScreen), findsNothing);
    expect(find.text('La douceur du matin'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Une bannière sans image ou sans cible n\'est pas envoyée',
      (t) async {
    await ouvrir(t);
    await toucher(t, find.bySemanticsLabel('Ajouter une bannière'));
    await toucher(t, find.text('Enregistrer'));
    expect(find.text('Donnez un titre à la bannière.'), findsOneWidget);
    await t.enterText(champ('Titre'), 'Packs');
    await toucher(t, find.text('Enregistrer'));
    expect(find.text('Ajoutez une image à la bannière.'), findsOneWidget);
    ImagePickerPlatform.instance =
        FausseGalerie(File('assets/images/logo_barista.png').readAsBytesSync());
    await toucher(t, find.text('Ajouter une image'));
    await toucher(t, find.text('Choisir dans la galerie'));
    await toucher(t, find.text('Une catégorie'));
    await toucher(t, find.text('Enregistrer'));
    expect(find.text('Choisissez la catégorie à ouvrir.'), findsOneWidget);
    expect(serveur.bannieres, hasLength(2));
    await toucher(t, find.widgetWithText(Puce, 'Packs'));
    await toucher(t, find.text('Enregistrer'));
    expect(serveur.bannieres.last['lien_id'], 'pack');
    expect(serveur.bannieres.last['image'], isNotNull);
    await fermer(t);
  });

  testWidgets('Masquer, déplacer et supprimer', (t) async {
    await ouvrir(t);
    await toucher(t, find.text('Ouvre les boissons'));
    await toucher(t, find.byType(Switch));
    await toucher(t, find.text('Enregistrer'));
    expect(find.text('Masquée'), findsOneWidget);

    final poignee = find.byType(ReorderableDragStartListener);
    final geste = await t.startGesture(t.getCenter(poignee.first));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 6; i++) {
      await geste.moveBy(const Offset(0, 60));
      await t.pump(const Duration(milliseconds: 60));
    }
    await geste.up();
    await attendre(t);
    expect(serveur.dernier('POST', '/admin/bannieres/ordre'), {
      'ids': ['b2', 'b1']
    });

    await toucher(t, find.text('Ouvre : Cappuccino'));
    await toucher(t, find.bySemanticsLabel('Supprimer la bannière'));
    await toucher(t, find.text('Supprimer'));
    expect(serveur.bannieres.single['id'], 'b2');
    expect(find.byType(CarrouselScreen), findsOneWidget);
    expect(find.text('Ouvre : Cappuccino'), findsNothing);
    await fermer(t);
  });
}
