<?php
declare(strict_types=1);

/** Erreur métier renvoyée telle quelle au client. */
final class ErreurApi extends RuntimeException
{
    public function __construct(public int $http, public string $codeErreur, string $message, public array $details = [])
    {
        parent::__construct($message);
    }
}

/** Contenu d'un fichier .env ; les lignes commençant par # sont des commentaires. */
function lire_env(string $chemin): array
{
    $sans = preg_replace('/^\s*#.*$/m', '', (string) file_get_contents($chemin));
    return parse_ini_string($sans, false, INI_SCANNER_RAW) ?: [];
}

function config(string $cle, string $defaut = ''): string
{
    static $fichier = null;
    if ($fichier === null) {
        $chemin = __DIR__ . '/../.env';
        $fichier = is_file($chemin) ? lire_env($chemin) : [];
    }
    $env = getenv($cle);
    return $env !== false ? $env : (string) ($fichier[$cle] ?? $defaut);
}

function bdd(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $pdo = new PDO(config('BDD_DSN'), config('BDD_UTILISATEUR') ?: null, config('BDD_MOT_DE_PASSE') ?: null, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ]);
        if ($pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'sqlite') {
            $pdo->exec('PRAGMA foreign_keys = ON');
            $pdo->exec('PRAGMA busy_timeout = 5000');
        }
    }
    return $pdo;
}

function requete(string $sql, array $valeurs = []): PDOStatement
{
    $r = bdd()->prepare($sql);
    $r->execute($valeurs);
    return $r;
}

function transaction(callable $travail): mixed
{
    // SQLite : verrou d'écriture pris d'emblée, sinon deux transactions lecture→écriture s'excluent.
    $sqlite = bdd()->getAttribute(PDO::ATTR_DRIVER_NAME) === 'sqlite';
    $sqlite ? bdd()->exec('BEGIN IMMEDIATE') : bdd()->beginTransaction();
    try {
        $resultat = $travail();
        $sqlite ? bdd()->exec('COMMIT') : bdd()->commit();
        return $resultat;
    } catch (Throwable $e) {
        $sqlite ? bdd()->exec('ROLLBACK') : bdd()->rollBack();
        throw $e;
    }
}

function dossierPublic(): string
{
    return __DIR__ . '/../public/';
}

/** Une photo envoyée est enregistrée en chemin relatif : son adresse suit celle du serveur. */
function urlImage(?string $image): ?string
{
    if ($image === null || !str_starts_with($image, 'photos/')) {
        return $image;
    }
    $base = config('URL_PUBLIQUE');
    if ($base === '') {
        $hote = $_SERVER['HTTP_HOST'] ?? '';
        $hote = preg_match('/^[a-z0-9.:\[\]-]+$/i', $hote) ? $hote : 'localhost';
        $script = str_replace('\\', '/', $_SERVER['SCRIPT_NAME'] ?? '');
        $dossier = str_ends_with($script, '/index.php') ? substr($script, 0, -strlen('/index.php')) : '';
        $base = (($_SERVER['HTTPS'] ?? 'off') === 'off' || $_SERVER['HTTPS'] === '' ? 'http' : 'https') . "://$hote$dossier";
    }
    return rtrim($base, '/') . "/$image";
}

function identifiant(): string
{
    return bin2hex(random_bytes(16));
}

/** Champ texte obligatoire (min > 0) ou facultatif, borné en longueur. */
function texte(array $corps, string $champ, int $min, int $max): string
{
    $v = $corps[$champ] ?? '';
    $v = is_string($v) ? trim($v) : '';
    $n = mb_strlen($v);
    if ($n < $min || $n > $max) {
        throw new ErreurApi(422, 'champ_invalide', "Le champ « $champ » est invalide.", ['champ' => $champ]);
    }
    return $v;
}

function telephone(array $corps): string
{
    $v = is_string($corps['telephone'] ?? null) ? preg_replace('/\D/', '', $corps['telephone']) : '';
    if (strlen($v) < 8 || strlen($v) > 15) {
        throw new ErreurApi(422, 'telephone_invalide', 'Numéro de téléphone invalide.', ['champ' => 'telephone']);
    }
    return $v;
}
