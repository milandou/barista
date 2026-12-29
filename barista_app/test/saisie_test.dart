import 'package:barista_app/screens/inscription.dart';
import 'package:barista_app/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('« Suivant » passe du mot de passe à sa confirmation', (t) async {
    await t.pumpWidget(const MaterialApp(home: InscriptionScreen()));
    await t.pump(const Duration(seconds: 1));
    Finder champ(String label) => find.descendant(
        of: find.widgetWithText(ChampTexte, label),
        matching: find.byType(EditableText));
    await t.showKeyboard(champ('Mot de passe'));
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pump(const Duration(seconds: 1));
    final confirmation =
        t.widget<EditableText>(champ('Confirmer le mot de passe'));
    expect(confirmation.focusNode.hasFocus, isTrue);
  });
}
