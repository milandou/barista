import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Applications du téléphone : appels et cartes. Renvoie `false` si aucune
/// application ne répond.
class Telephone {
  static Future<bool> appeler(String numero) =>
      _ouvrir(Uri(scheme: 'tel', path: numero));

  /// Recherche l'adresse dans l'application de cartes du livreur.
  static Future<bool> itineraire(String adresse) async {
    final q = Uri.encodeComponent(adresse);
    final locale = defaultTargetPlatform == TargetPlatform.iOS
        ? Uri.parse('https://maps.apple.com/?q=$q')
        : Uri.parse('geo:0,0?q=$q');
    return await _ouvrir(locale) ||
        await _ouvrir(
            Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'));
  }

  static Future<bool> _ouvrir(Uri u) async {
    try {
      return await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
