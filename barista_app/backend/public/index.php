<?php
declare(strict_types=1);

// Serveur de développement de PHP : il sert lui-même les photos. Sous Apache, c'est .htaccess.
if (PHP_SAPI === 'cli-server' && preg_match('#^/photos/[a-f0-9]{32}\.(jpg|png|webp)$#', $_SERVER['REQUEST_URI']) && is_file(__DIR__ . $_SERVER['REQUEST_URI'])) {
    header('Content-Type: ' . mime_content_type(__DIR__ . $_SERVER['REQUEST_URI']));
    readfile(__DIR__ . $_SERVER['REQUEST_URI']);
    exit;
}

require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
require __DIR__ . '/../src/code_pin.php';
require __DIR__ . '/../src/catalogue.php';
require __DIR__ . '/../src/commandes.php';
require __DIR__ . '/../src/livraisons.php';
require __DIR__ . '/../src/admin.php';

ini_set('display_errors', '0');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');
if ($origine = config('CORS_ORIGINE')) {
    header("Access-Control-Allow-Origin: $origine");
    header('Vary: Origin');
    header('Access-Control-Allow-Headers: Authorization, Content-Type');
    header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE');
}
$methode = $_SERVER['REQUEST_METHOD'];
if ($methode === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function repondre(int $http, mixed $donnees): never
{
    http_response_code($http);
    echo json_encode($donnees, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
    exit;
}

try {
    $chemin = (string) parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
    // Sous Apache : préfixe du dossier. Avec php -S, SCRIPT_NAME reprend l'URL demandée.
    $script = str_replace('\\', '/', $_SERVER['SCRIPT_NAME']);
    $base = str_ends_with($script, '/index.php') ? substr($script, 0, -strlen('/index.php')) : '';
    if ($base !== '' && str_starts_with($chemin, $base)) {
        $chemin = substr($chemin, strlen($base));
    }
    $route = $methode . ' /' . trim(preg_replace('#^/index\.php#', '', $chemin), '/');

    $corps = [];
    $envoiPhoto = preg_match('#^POST /admin/(produits|bannieres)/([a-z0-9_-]{1,60})/photo$#', $route, $photo) === 1;
    if (!$envoiPhoto && in_array($methode, ['POST', 'PUT'], true) && ($brut = (string) file_get_contents('php://input')) !== '') {
        $corps = json_decode($brut, true, 16);
        if (!is_array($corps)) {
            throw new ErreurApi(400, 'json_invalide', 'Requête illisible.');
        }
    }
    $entete = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    $jeton = preg_match('/^Bearer ([a-f0-9]{64})$/', $entete, $m) ? $m[1] : '';
    $client = fn (): array => Comptes::exiger($jeton, 'client');

    switch ($route) {
        case 'POST /auth/inscription': repondre(201, Comptes::inscrire($corps));
        case 'POST /auth/connexion': repondre(200, Comptes::connecter($corps, $_SERVER['REMOTE_ADDR'] ?? ''));
        case 'POST /auth/deconnexion': Comptes::fermer($jeton); repondre(200, ['ok' => true]);
        case 'GET /catalogue': repondre(200, Catalogue::publier());
        case 'GET /profil': repondre(200, Comptes::vue($client()));
        case 'PUT /profil': repondre(200, Comptes::modifier($client(), $corps));
        case 'GET /adresses': repondre(200, Comptes::adresses($client()));
        case 'POST /adresses': repondre(201, Comptes::enregistrerAdresse($client(), $corps, null));
        case 'GET /commandes': repondre(200, Commandes::lister($client()));
        case 'POST /commandes': repondre(201, Commandes::creer($client(), $corps));
    }
    if (preg_match('#^(PUT|DELETE) /adresses/([a-f0-9]{32})$#', $route, $m)) {
        if ($m[1] === 'PUT') {
            repondre(200, Comptes::enregistrerAdresse($client(), $corps, $m[2]));
        }
        Comptes::supprimerAdresse($client(), $m[2]);
        repondre(200, ['ok' => true]);
    }
    if (preg_match('#^GET /commandes/(CMD-[A-F0-9]{8})$#', $route, $m)) {
        repondre(200, Commandes::lire($client(), $m[1]));
    }
    if ($route === 'POST /admin/connexion') {
        repondre(200, Comptes::connecter($corps, $_SERVER['REMOTE_ADDR'] ?? '', ['admin']));
    }
    if (str_contains($route, ' /admin/')) {
        $admin = Comptes::exiger($jeton, 'admin'); // avant toute route d'administration
        if ($envoiPhoto) {
            $octets = (string) file_get_contents('php://input', length: 5 * 1024 * 1024 + 1);
            repondre(200, $photo[1] === 'produits' ? Admin::photo($photo[2], $octets) : Admin::photoBanniere($photo[2], $octets));
        }
        switch ($route) {
            case 'GET /admin/tableau': repondre(200, Admin::tableau());
            case 'GET /admin/commandes': repondre(200, Admin::commandes($_GET));
            case 'GET /admin/catalogue': repondre(200, Catalogue::publier());
            case 'POST /admin/produits': repondre(201, Admin::enregistrerProduit(null, $corps));
            case 'POST /admin/categories': repondre(201, Admin::enregistrerCategorie(null, $corps));
            case 'GET /admin/bannieres': repondre(200, Catalogue::bannieresAdmin());
            case 'POST /admin/bannieres': repondre(201, Admin::enregistrerBanniere(null, $corps));
            case 'POST /admin/bannieres/ordre': repondre(200, Admin::ordonnerBannieres($corps));
            case 'GET /admin/reglages': repondre(200, Catalogue::reglages());
            case 'PUT /admin/reglages': repondre(200, Admin::modifierReglages($corps));
            case 'GET /admin/clients': repondre(200, Admin::clients($_GET));
            case 'GET /admin/livreurs': repondre(200, Admin::livreurs());
            case 'POST /admin/livreurs': repondre(201, Admin::enregistrerLivreur(null, $corps));
            case 'PUT /admin/mot_de_passe': Comptes::modifierMotDePasse($admin, $corps, $jeton); repondre(200, ['ok' => true]);
        }
        if (preg_match('#^(\w+) /admin/commandes/(CMD-[A-F0-9]{8})(/statut|/livreur)?$#', $route, $m)) {
            match ($m[1] . ($m[3] ?? '')) {
                'GET' => repondre(200, Admin::commande($m[2])),
                'POST/statut' => repondre(200, Admin::statut($m[2], $corps)),
                'POST/livreur' => repondre(200, Admin::attribuer($m[2], $corps)),
                default => null,
            };
        }
        if (preg_match('#^(\w+) /admin/(produits|bannieres|categories|livreurs|utilisateurs)/([a-z0-9_-]{1,60})(/disponible|/photo|/actif)?$#', $route, $m)) {
            $id = $m[3];
            switch ("$m[1] $m[2]" . ($m[4] ?? '')) {
                case 'PUT produits': repondre(200, Admin::enregistrerProduit($id, $corps));
                case 'DELETE produits': Admin::supprimerProduit($id); repondre(200, ['ok' => true]);
                case 'POST produits/disponible': repondre(200, Admin::disponibilite($id, $corps));
                case 'DELETE produits/photo': repondre(200, Admin::supprimerPhoto($id));
                case 'PUT bannieres': repondre(200, Admin::enregistrerBanniere($id, $corps));
                case 'DELETE bannieres': Admin::supprimerBanniere($id); repondre(200, ['ok' => true]);
                case 'PUT categories': repondre(200, Admin::enregistrerCategorie($id, $corps));
                case 'DELETE categories': repondre(200, Admin::supprimerCategorie($id));
                case 'PUT livreurs': repondre(200, Admin::enregistrerLivreur($id, $corps));
                case 'POST utilisateurs/actif': Admin::activer($id, $corps); repondre(200, ['ok' => true]);
            }
        }
    }
    // Application livreur.
    if ($route === 'POST /livreur/connexion') {
        repondre(200, Comptes::connecter($corps, $_SERVER['REMOTE_ADDR'] ?? '', ['livreur']));
    }
    if (preg_match('#^\w+ /(livreur|livraisons)(/|$)#', $route)) {
        $livreur = Comptes::exiger($jeton, 'livreur'); // avant toute route de livreur
        switch ($route) {
            case 'GET /livraisons': repondre(200, Livraisons::enCours($livreur));
            case 'GET /livraisons/terminees': repondre(200, Livraisons::terminees($livreur, $_GET));
            case 'GET /livreur/bilan': repondre(200, Livraisons::bilan($livreur));
            case 'PUT /livreur/mot_de_passe': Comptes::modifierMotDePasse($livreur, $corps, $jeton); repondre(200, ['ok' => true]);
        }
        if (preg_match('#^(\w+) /livraisons/(CMD-[A-F0-9]{8})(/depart|/valider)?$#', $route, $m)) {
            match ($m[1] . ($m[3] ?? '')) {
                'GET' => repondre(200, Livraisons::lire($livreur, $m[2])),
                'POST/depart' => repondre(200, Livraisons::partir($livreur, $m[2])),
                'POST/valider' => repondre(200, Commandes::valider($livreur, $m[2], $corps)),
                default => null,
            };
        }
    }
    throw new ErreurApi(404, 'route_introuvable', 'Ressource introuvable.');
} catch (ErreurApi $e) {
    repondre($e->http, ['erreur' => $e->codeErreur, 'message' => $e->getMessage()] + $e->details);
} catch (Throwable $e) {
    error_log((string) $e);
    repondre(500, ['erreur' => 'interne', 'message' => 'Service momentanément indisponible.']);
}
