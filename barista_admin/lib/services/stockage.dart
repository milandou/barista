import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Petites données locales : session, panier, favoris, préférences.
/// Une panne de stockage ne doit jamais bloquer l'application.
class Stockage {
  static Future<dynamic> lire(String cle) async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(cle);
      return v == null ? null : jsonDecode(v);
    } catch (_) {
      return null;
    }
  }

  static Future<void> ecrire(String cle, Object? valeur) async {
    try {
      final p = await SharedPreferences.getInstance();
      valeur == null
          ? await p.remove(cle)
          : await p.setString(cle, jsonEncode(valeur));
    } catch (_) {}
  }
}
