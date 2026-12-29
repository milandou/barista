<?php
// php bin/installer.php : crée .env (avec une clé PIN aléatoire) s'il manque, la base, les tables et le catalogue de départ.
// Peut être relancé sans risque : rien d'existant n'est modifié.
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
$env = __DIR__ . '/../.env';
if (!is_file($env) && getenv('PIN_CLE') === false) {
    $m = (string) file_get_contents(__DIR__ . '/../.env.example');
    file_put_contents($env, preg_replace('/^PIN_CLE=$/m', 'PIN_CLE="' . base64_encode(random_bytes(32)) . '"', $m));
    echo "backend/.env créé.\n";
}
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/catalogue.php';
if (preg_match('/^(mysql:.*?);?dbname=(\w+)/', config('BDD_DSN'), $m)) {
    try {
        (new PDO($m[1], config('BDD_UTILISATEUR'), config('BDD_MOT_DE_PASSE')))
            ->exec("CREATE DATABASE IF NOT EXISTS `$m[2]` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
    } catch (PDOException) {
        // Hébergement mutualisé : la base se crée dans le panneau, la connexion ci-dessous dira si elle manque.
    }
}
try {
    bdd();
} catch (PDOException $e) {
    fwrite(STDERR, "Connexion impossible : vérifiez BDD_* dans backend/.env et que MySQL est démarré.\n{$e->getMessage()}\n");
    exit(1);
}
// Le carrousel n'est rempli qu'à la création de sa table : une bannière supprimée ne revient pas.
$carrousel = false;
try {
    bdd()->query('SELECT 1 FROM bannieres LIMIT 1');
} catch (PDOException) {
    $carrousel = true;
}
$sql = preg_replace('/--.*$/m', '', (string) file_get_contents(__DIR__ . '/../sql/schema.sql'));
foreach (array_filter(array_map('trim', explode(';', $sql))) as $requete) {
    bdd()->exec($requete);
}
// Base installée avant l'application d'administration.
try {
    bdd()->query('SELECT actif FROM utilisateurs LIMIT 1');
} catch (PDOException) {
    bdd()->exec('ALTER TABLE utilisateurs ADD COLUMN actif TINYINT NOT NULL DEFAULT 1');
}
echo "Tables prêtes.\n", Catalogue::importer() ? "Catalogue de départ importé.\n" : "Catalogue existant conservé.\n";
if ($carrousel) {
    Catalogue::importerBannieres();
    echo "Carrousel de départ importé.\n";
}
