<?php
// php bin/comptes_test.php : crée un client, un livreur et un administrateur d'essai. Base locale uniquement.
// Les mots de passe sont tirés au hasard et notés dans comptes_test.txt, jamais versionné.
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
const COMPTES_TEST = [
    ['client', 'Client Test', '060000001'],
    ['livreur', 'Livreur Test', '060000002'],
    ['admin', 'Admin Test', '060000003'],
];
if (!preg_match('/host=(127\.0\.0\.1|localhost)\b/', config('BDD_DSN'))) {
    exit("Refusé : réservé à une base locale.\n");
}
foreach (COMPTES_TEST as [$role, $nom, $tel]) {
    $mdp = bin2hex(random_bytes(5));
    try {
        Comptes::creer($role, $nom, $tel, $mdp);
        file_put_contents(__DIR__ . '/../comptes_test.txt', "$role $tel $mdp\n", FILE_APPEND);
        echo "$nom créé ($tel), mot de passe dans comptes_test.txt.\n";
    } catch (ErreurApi $e) {
        echo "$nom : {$e->getMessage()}\n";
    }
}
