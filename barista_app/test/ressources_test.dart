import 'dart:convert';
import 'dart:io';

import 'package:barista_app/widgets/icone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chaque icône existe, en 24×24, monochrome et sans fond', () {
    for (final i in AppIcone.values) {
      final f = File(i.chemin);
      expect(f.existsSync(), isTrue, reason: i.chemin);
      final svg = f.readAsStringSync();
      expect(svg, contains('viewBox="0 0 24 24"'), reason: i.chemin);
      // Un fond opaque devient un carré plein une fois teinté : c'était le
      // défaut des anciennes icônes Accueil, Commandes et Profil.
      expect(
          RegExp(r'<rect[^>]*(width="(24|800|100%)|fill="(white|#fff))',
                  caseSensitive: false)
              .hasMatch(svg),
          isFalse,
          reason: '${i.chemin} a un fond');
      expect(svg, isNot(contains('<style')),
          reason: '${i.chemin} : flutter_svg ignore les styles CSS');
    }
  });

  test('les images du catalogue existent et les icônes serveur sont connues',
      () {
    final cat =
        jsonDecode(File('assets/data/catalogue_demo.json').readAsStringSync())
            as Map<String, dynamic>;
    final noms = AppIcone.values.map((i) => i.fichier).toSet();
    for (final c in cat['categories'] as List) {
      expect(noms, contains(c['icone']));
    }
    final formats = <String>{};
    for (final p in cat['produits'] as List) {
      if (p['image'] != null) {
        expect(File(p['image'] as String).existsSync(), isTrue,
            reason: '${p['id']}');
      }
      for (final f in p['formats'] as List) {
        expect(formats.add(f['id'] as String), isTrue,
            reason: 'format en double : ${f['id']}');
      }
    }
    for (final p in cat['produits'] as List) {
      for (final a in p['contenu'] as List? ?? const []) {
        expect(formats, contains(a['format_id']));
      }
    }
  });

  test('la démonstration et le backend partagent le même catalogue', () {
    final a =
        jsonDecode(File('assets/data/catalogue_demo.json').readAsStringSync());
    final b =
        jsonDecode(File('backend/data/catalogue.json').readAsStringSync());
    expect(a, equals(b));
  });
}
