import 'package:barista_app/managers/catalogue_manager.dart';
import 'package:barista_app/managers/commandes_manager.dart';
import 'package:barista_app/managers/panier_manager.dart';
import 'package:barista_app/managers/utilisateur_manager.dart';
import 'package:barista_app/models/commande.dart';
import 'package:barista_app/models/compte.dart';
import 'package:barista_app/services/api_demo.dart';
import 'package:barista_app/services/barista_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cat = CatalogueManager.instance,
      panier = PanierManager.instance,
      cmd = CommandesManager.instance;
  var heure = DateTime(2026, 1, 5, 10);
  late ApiDemo api;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    heure = DateTime(2026, 1, 5, 10);
    cat.horloge = () => heure;
    api = ApiDemo(latence: Duration.zero, horloge: () => heure);
    BaristaApi.instance = api;
    await UtilisateurManager.instance
        .inscrire('Awa Test', '061234567', 'secret1');
    await cat.charger();
    panier.vider();
  });
  tearDown(() => UtilisateurManager.instance.deconnecter());

  int prix(String id) {
    final (p, f) = cat.trouverFormat(id)!;
    return cat.prixDe(p, f);
  }

  Future<BrouillonCommande> brouillon(
      {String cle = 'cle-1', int? total}) async {
    final a = await UtilisateurManager.instance.enregistrerAdresse(
        const Adresse(
            id: '',
            type: TypeAdresse.bureau,
            libelle: 'Bureau',
            quartier: 'Centre',
            detail: 'Rue 1',
            telephone: '061234567'));
    return BrouillonCommande(
        cleIdempotence: cle,
        adresseId: a.id,
        paiement: 'especes',
        note: '',
        totalAttendu: total ?? panier.totalPrix,
        quantites: panier.quantites);
  }

  test('l\'happy hour baisse les boissons entre 15 h et 17 h seulement', () {
    expect(prix('espresso-simple'), 2500);
    heure = DateTime(2026, 1, 5, 15);
    expect(prix('espresso-simple'), 2000);
    heure = DateTime(2026, 1, 5, 17);
    expect(prix('espresso-simple'), 2500);
  });

  test('un pack n\'annonce une économie que si elle est réelle', () {
    final (p, f) = cat.trouverFormat('pack-matin-2')!;
    expect(cat.economie(p, f), 2 * 3800 + 2 * 1500 - 9500);
    // Pendant l'happy hour, les cappuccinos seuls reviennent moins cher.
    heure = DateTime(2026, 1, 5, 16);
    expect(cat.economie(p, f), 0);
  });

  test('la recherche ignore accents et casse, et classe par nom', () {
    expect(cat.rechercher('AMERICAIN').first.id, 'americain');
    expect(
        cat.rechercher('latte').first.nom.toLowerCase(), startsWith('latte'));
    expect(cat.rechercher('zzz'), isEmpty);
    expect(cat.rechercher('  '), isEmpty);
  });

  test('le panier cumule, plafonne, supprime et suit les prix du catalogue',
      () {
    final f = cat.trouverFormat('espresso-simple')!.$2;
    panier.ajouter(f);
    panier.ajouter(f, 2);
    expect(panier.totalArticles, 3);
    expect(panier.totalPrix, 7500);
    heure = DateTime(2026, 1, 5, 16);
    expect(panier.totalPrix, 6000);
    expect(panier.economies, 1500);
    panier.definir(f.id, 500);
    expect(panier.quantiteDe(f.id), PanierManager.quantiteMax);
    panier.definir(f.id, 0);
    expect(panier.estVide, isTrue);
  });

  test('commande, étapes, code PIN à usage unique', () async {
    panier.ajouter(cat.trouverFormat('espresso-simple')!.$2, 2);
    final c = await cmd.commander(await brouillon());
    expect(c.pin, matches(RegExp(r'^\d{6}$')));
    expect(c.statut, StatutCommande.confirmee);
    expect(c.livreur, isNull);

    heure = heure.add(const Duration(seconds: 20));
    await cmd.charger();
    expect(cmd.trouver(c.reference)!.statut, StatutCommande.enPreparation);
    expect(cmd.derniereAlerte.value!.statut, StatutCommande.enPreparation);

    heure = heure.add(const Duration(minutes: 5));
    await cmd.charger();
    expect(cmd.trouver(c.reference)!.statut, StatutCommande.enLivraison);
    expect(cmd.trouver(c.reference)!.livreur, isNotNull);

    final faux = c.pin == '000000' ? '111111' : '000000';
    await expectLater(
        api.simulerRemise(c.reference, faux),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'pin_incorrect')));
    await api.simulerRemise(c.reference, c.pin!);
    await expectLater(
        api.simulerRemise(c.reference, c.pin!),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'pin_deja_utilise')));
    await cmd.charger();
    expect(cmd.trouver(c.reference)!.statut, StatutCommande.livree);
    expect(cmd.trouver(c.reference)!.pin, isNull);
    expect(cmd.actives, isEmpty);
    expect(cmd.terminees, hasLength(1));

    panier.vider();
    expect(panier.recommander(cmd.terminees.first), 0);
    expect(panier.quantiteDe('espresso-simple'), 2);
  });

  test('un renvoi ne crée pas de doublon, un total périmé est refusé',
      () async {
    panier.ajouter(cat.trouverFormat('espresso-simple')!.$2);
    final b = await brouillon();
    final x = await cmd.commander(b), y = await cmd.commander(b);
    expect(y.reference, x.reference);
    expect(cmd.commandes, hasLength(1));
    await expectLater(
        cmd.commander(await brouillon(cle: 'cle-2', total: 1)),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'total_modifie')));
  });

  test('les notifications passent à lues', () async {
    panier.ajouter(cat.trouverFormat('espresso-simple')!.$2);
    await cmd.commander(await brouillon());
    expect(cmd.nonLues, 1);
    cmd.marquerLues();
    expect(cmd.nonLues, 0);
  });

  test('la déconnexion efface session, commandes et panier', () async {
    panier.ajouter(cat.trouverFormat('espresso-simple')!.$2);
    await cmd.commander(await brouillon());
    await UtilisateurManager.instance.deconnecter();
    expect(UtilisateurManager.instance.connecte, isFalse);
    expect(BaristaApi.instance.jeton, isNull);
    expect(cmd.commandes, isEmpty);
    expect(panier.estVide, isTrue);
  });
}
