<?php
// php bin/livreur.php "Nom" 06xxxxxxxx  (mot de passe lu sur l'entrée standard)
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
if ($argc !== 3) {
    exit("Usage : php bin/livreur.php \"Nom\" telephone\n");
}
fwrite(STDERR, 'Mot de passe : ');
$mdp = trim((string) fgets(STDIN));
strlen($mdp) >= 8 || exit("8 caractères minimum.\n");
try {
    Comptes::creer('livreur', $argv[1], telephone(['telephone' => $argv[2]]), $mdp);
    echo "Livreur créé.\n";
} catch (ErreurApi $e) {
    fwrite(STDERR, $e->getMessage() . "\n");
    exit(1);
}
