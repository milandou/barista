import 'dart:typed_data';

import 'package:barista_admin/main.dart';
import 'package:barista_admin/managers/session_manager.dart';
import 'package:barista_admin/services/admin_api.dart';
import 'package:barista_admin/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'faux_serveur.dart';

late FauxServeur serveur;

Finder champ(String label) => find.descendant(
    of: find.widgetWithText(ChampTexte, label),
    matching: find.byType(EditableText));

/// Laisse finir requêtes et transitions (les squelettes ne s'arrêtent jamais).
Future<void> attendre(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> toucher(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await attendre(t);
}

Future<void> demarrer(WidgetTester t,
    {Size taille = const Size(390, 844), double texte = 1}) async {
  t.view.physicalSize = taille;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = texte;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({});
  serveur = FauxServeur();
  AdminApi.instance = serveur.api();
  await t.pumpWidget(const BaristaAdminApp());
  await attendre(t);
}

Future<void> connecter(WidgetTester t) async {
  await t.enterText(champ('Téléphone'), '060000003');
  await t.enterText(champ('Mot de passe'), 'bon-mot-de-passe');
  await toucher(t, find.text('Se connecter'));
  await attendre(t);
}

/// Arrête les minuteries avant la fin du test.
Future<void> fermer(WidgetTester t) async {
  SessionManager.instance.oublier();
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6));
}

Future<void> onglet(WidgetTester t, String nom) =>
    toucher(t, find.text(nom).last);

/// Rend toujours la même photo, sans ouvrir la galerie.
class FausseGalerie extends ImagePickerPlatform {
  final Uint8List octets;
  FausseGalerie(this.octets);

  @override
  Future<XFile?> getImageFromSource(
          {required ImageSource source,
          ImagePickerOptions options = const ImagePickerOptions()}) async =>
      XFile.fromData(octets);
}
