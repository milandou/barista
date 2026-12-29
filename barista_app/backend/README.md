# API BARISTA

API PHP 8.1+ (PDO, OpenSSL) partagée par l'application cliente, l'application d'administration (`barista_admin`) et l'application livreur (`barista_livreur`).

## Installation avec XAMPP (poste de développement)

Apache et MySQL démarrés dans XAMPP, puis :

```
php bin/installer.php      # crée .env, la base barista_db, les tables et le catalogue de départ
php bin/comptes_test.php   # facultatif : un client, un livreur et un administrateur d'essai (identifiants notés dans comptes_test.txt)
```

Apache sert `public/` par un lien, sans copie des fichiers (PowerShell) :

```
New-Item -ItemType Junction -Path C:\xampp\htdocs\api_barista -Target <projet>\backend\public
```

L'API répond alors sur `http://localhost/api_barista/catalogue`. Depuis un téléphone sur le même Wi-Fi,
utiliser l'adresse IP du PC (`ipconfig`) :
`flutter run --dart-define=API_URL=http://192.168.1.80/api_barista`. Si cette adresse change, recompiler.

## Mise en ligne

Le site doit pointer sur `public/` uniquement, en **HTTPS** : les jetons et les codes PIN y transitent.
Dans `.env` : utilisateur MySQL dédié avec mot de passe, jamais `root`. Ne pas lancer `comptes_test.php`.

Si le serveur est derrière un proxy, renseigner `URL_PUBLIQUE` dans `.env` : elle sert aux adresses des photos.

## Exploitation

Le premier administrateur se crée sur le serveur ; tout le reste se fait dans l'application `barista_admin` :

```
php bin/admin.php "Nom" 06xxxxxxxx
```

Un numéro de téléphone n'a qu'un seul compte (client, livreur ou administrateur). `bin/livreur.php` et `bin/statut.php` restent disponibles en dépannage.

Le catalogue vit en base ; `data/catalogue.json` ne sert qu'au premier remplissage. Les photos envoyées sont dans `public/photos/` (à sauvegarder avec la base). Le serveur recalcule toujours les prix. « Les plus commandés » vient des ventes réelles.

## Routes

| Route | Rôle |
|---|---|
| `POST /auth/inscription`, `/auth/connexion`, `/auth/deconnexion` | compte client (jeton `Bearer`, 30 jours) |
| `GET /catalogue` | catégories, produits, formats, livraison, paiements |
| `GET·PUT /profil`, `GET·POST /adresses`, `PUT·DELETE /adresses/{id}` | profil |
| `GET·POST /commandes`, `GET /commandes/{ref}` | commandes ; `cle_idempotence` évite les doublons |

### Administration (jeton d'un compte `admin`, 7 jours)

| Route | Rôle |
|---|---|
| `POST /admin/connexion`, `PUT /admin/mot_de_passe` | accès |
| `GET /admin/tableau` | encaissé sur 7 jours, commandes en cours, meilleures ventes |
| `GET /admin/commandes?statut=&q=&client=&livreur=&page=`, `GET /admin/commandes/{ref}` | commandes ; `statut` accepte aussi `actives` et `terminees` |
| `POST /admin/commandes/{ref}/statut` `{"statut","livreur_id"}`, `POST …/{ref}/livreur` | étape suivante, annulation, attribution |
| `GET /admin/catalogue`, `POST /admin/produits`, `PUT·DELETE /admin/produits/{id}` | produits, formats et packs |
| `POST …/{id}/disponible`, `POST·DELETE …/{id}/photo` | rupture ; photo JPEG, PNG ou WebP de 5 Mo au plus, en corps brut |
| `POST /admin/categories`, `PUT·DELETE /admin/categories/{id}` | catégories |
| `GET·POST /admin/bannieres`, `PUT·DELETE /admin/bannieres/{id}` | carrousel d'accueil : `sur_titre`, `titre`, `badge`, `bouton`, `lien_type` (`produit`, `categorie`, `offres`, `catalogue`, `happy_hour`), `lien_id`, `actif` ; 10 bannières au plus |
| `POST /admin/bannieres/{id}/photo` | image de la bannière (corps brut) ; sans image, elle n'est pas montrée aux clients |
| `POST /admin/bannieres/ordre` `{"ids": […]}` | nouvel ordre, avec tous les identifiants |
| `GET·PUT /admin/reglages` | Happy Hour et frais de livraison |
| `GET /admin/clients`, `GET·POST /admin/livreurs`, `PUT /admin/livreurs/{id}`, `POST /admin/utilisateurs/{id}/actif` | comptes |

Le code PIN n'est jamais transmis à l'administration, qui ne peut pas non plus marquer une commande `livree`.

Erreurs : `{"erreur": "code", "message": "texte affichable"}`.

## Code PIN de remise

- 6 chiffres tirés par le serveur, uniques parmi les commandes en cours, renvoyés au seul client propriétaire.
- Chiffré en base (AES-256-GCM) ; la comparaison passe par un HMAC.
- Validation réservée au livreur attribué, commande `en_livraison`. Réponses : `pin_incorrect` (avec `essais_restants`), `pin_bloque` (5 erreurs = 15 min), `pin_deja_utilise`.
- À la validation, statut et effacement du code se font dans la même écriture : il n'est pas réutilisable. `livree` ne peut être obtenu autrement.

## Tests

`php tests/test_api.php`, `php tests/test_admin.php` et `php tests/test_livreur.php` (SQLite temporaire), ou avec `BDD_DSN` / `BDD_UTILISATEUR` sur une base MySQL de test vide.

## Livreurs

Un livreur ne voit que les commandes qui lui sont confiées, sans leur code PIN. Une fois la commande terminée, le numéro
et l'adresse précise du client ne lui sont plus transmis.

| Route | Rôle |
|---|---|
| `POST /livreur/connexion`, `PUT /livreur/mot_de_passe` | accès |
| `GET /livraisons`, `GET /livraisons/{ref}` | commandes en cours ; `pin_attente` : secondes avant un nouvel essai |
| `GET /livraisons/terminees?page=` | historique |
| `POST /livraisons/{ref}/depart` | commande récupérée : passe de `en_preparation` à `en_livraison` |
| `POST /livraisons/{ref}/valider` `{"pin":"123456"}` | confirme la remise avec le code donné par le client |
| `GET /livreur/bilan` | remises du jour et montants encaissés par moyen de paiement |

## Carrousel d'accueil

`GET /catalogue` renvoie `bannieres` : seulement celles qui sont actives et illustrées, dans l'ordre choisi. Un texte
laissé vide est rempli par l'application cliente avec la valeur du moment (prix du produit, horaires et remise du
Happy Hour). Supprimer un produit ou une catégorie masque les bannières qui y menaient.

Base installée avant le carrousel : relancer `php bin/installer.php` crée la table et y met les trois bannières d'origine.
