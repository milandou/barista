<?php
declare(strict_types=1);

/**
 * Code PIN de remise.
 * - tiré par le serveur (random_int), 6 chiffres, unique parmi les commandes en cours ;
 * - chiffré au repos (le client doit pouvoir le relire) et indexé par un HMAC ;
 * - effacé à la validation : un code consommé ne peut plus jamais correspondre.
 */
final class CodePin
{
    private static function cle(string $usage): string
    {
        $c = base64_decode(config('PIN_CLE'), true);
        if ($c === false || strlen($c) !== 32) {
            throw new RuntimeException('PIN_CLE absente ou invalide (32 octets en base64 attendus).');
        }
        return hash_hkdf('sha256', $c, 32, $usage);
    }

    public static function empreinte(string $pin): string
    {
        return hash_hmac('sha256', $pin, self::cle('empreinte'));
    }

    public static function generer(): string
    {
        do {
            $pin = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        } while (requete('SELECT 1 FROM commandes WHERE pin_empreinte = ?', [self::empreinte($pin)])->fetch());
        return $pin;
    }

    public static function chiffrer(string $pin, string $commandeId): string
    {
        $iv = random_bytes(12);
        $c = openssl_encrypt($pin, 'aes-256-gcm', self::cle('chiffrement'), OPENSSL_RAW_DATA, $iv, $tag, $commandeId);
        return base64_encode($iv . $tag . $c);
    }

    public static function dechiffrer(string $donnees, string $commandeId): string
    {
        $b = base64_decode($donnees);
        $pin = openssl_decrypt(substr($b, 28), 'aes-256-gcm', self::cle('chiffrement'), OPENSSL_RAW_DATA,
            substr($b, 0, 12), substr($b, 12, 16), $commandeId);
        if ($pin === false) {
            throw new RuntimeException('Code PIN illisible : PIN_CLE a changé ?');
        }
        return $pin;
    }
}
