<?php
// php bin/statut.php CMD-XXXXXXXX en_preparation|en_livraison|annulee [telephone_livreur]
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
require __DIR__ . '/../src/code_pin.php';
require __DIR__ . '/../src/catalogue.php';
require __DIR__ . '/../src/commandes.php';
if ($argc < 3) {
    exit("Usage : php bin/statut.php REFERENCE STATUT [telephone_livreur]\n");
}
try {
    Commandes::avancer($argv[1], $argv[2], isset($argv[3]) ? preg_replace('/\D/', '', $argv[3]) : null);
    echo "{$argv[1]} : {$argv[2]}\n";
} catch (ErreurApi $e) {
    fwrite(STDERR, $e->getMessage() . "\n");
    exit(1);
}
