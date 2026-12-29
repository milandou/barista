<?php
// php bin/admin.php "Nom" 06xxxxxxxx  (mot de passe lu sur l'entrée standard) : crée un administrateur.
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
if ($argc !== 3) {
    exit("Usage : php bin/admin.php \"Nom\" telephone\n");
}
fwrite(STDERR, 'Mot de passe (8 caractères minimum) : ');
try {
    Comptes::creer('admin', $argv[1], telephone(['telephone' => $argv[2]]), Comptes::motDePasse(trim((string) fgets(STDIN)), 8));
    echo "Administrateur créé.\n";
} catch (ErreurApi $e) {
    fwrite(STDERR, $e->getMessage() . "\n");
    exit(1);
}
