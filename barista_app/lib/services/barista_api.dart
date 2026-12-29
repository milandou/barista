import '../config/app_config.dart';
import '../models/commande.dart';
import '../models/compte.dart';
import '../models/produit.dart';
import 'api_demo.dart';
import 'api_http.dart';

/// Erreur prête à afficher ; [code] sert aux traitements particuliers.
class ApiException implements Exception {
  final String code;
  final String message;
  const ApiException(this.code, this.message);

  bool get horsLigne => code == 'reseau';

  @override
  String toString() => message;
}

/// Contrat entre l'application et le backend (voir backend/README.md).
abstract class BaristaApi {
  static BaristaApi instance =
      AppConfig.demo ? ApiDemo() : ApiHttp(AppConfig.apiUrl);

  /// Jeton de la session en cours.
  String? jeton;

  /// Appelé quand le serveur refuse le jeton.
  void Function()? surSessionExpiree;

  Future<Session> connexion(String telephone, String motDePasse);
  Future<Session> inscription(String nom, String telephone, String motDePasse);
  Future<void> deconnexion();
  Future<Utilisateur> modifierProfil(Utilisateur u);

  Future<Catalogue> catalogue();

  Future<List<Adresse>> adresses();
  Future<Adresse> enregistrerAdresse(Adresse a);
  Future<void> supprimerAdresse(String id);

  Future<List<Commande>> commandes();
  Future<Commande> commande(String reference);
  Future<Commande> commander(BrouillonCommande b);
}
