<?php
// Outils communs aux tests : démarre l'API sur une base vierge.
// Par défaut SQLite temporaire ; BDD_DSN / BDD_UTILISATEUR permettent de viser une base MySQL de test VIDE.
declare(strict_types=1);
PHP_SAPI === 'cli' || exit;
$tmp = sys_get_temp_dir() . '/barista_' . bin2hex(random_bytes(4)) . '.sqlite';
if (getenv('BDD_DSN') === false) {
    putenv("BDD_DSN=sqlite:$tmp");
}
putenv('PIN_CLE=' . base64_encode(random_bytes(32)));
putenv('FRAIS_LIVRAISON=500');
require __DIR__ . '/../src/socle.php';
require __DIR__ . '/../src/comptes.php';
require __DIR__ . '/../src/code_pin.php';
require __DIR__ . '/../src/catalogue.php';
require __DIR__ . '/../src/commandes.php';
require __DIR__ . '/../src/livraisons.php';
require __DIR__ . '/../src/admin.php';
exec(escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__DIR__ . '/../bin/installer.php'), $o, $r);
$r === 0 || exit("installation impossible\n");

$ports = [];
$serveurs = [];
for ($i = 0; $i < 6; $i++) { // plusieurs processus : permet de tester de vraies requêtes simultanées
    $port = 18200 + random_int(0, 900) * 6 + $i;
    $ports[] = $port;
    $serveurs[] = proc_open([PHP_BINARY, '-S', "127.0.0.1:$port", __DIR__ . '/../public/index.php'], [1 => ['file', PHP_OS_FAMILY === 'Windows' ? 'NUL' : '/dev/null', 'w'], 2 => ['file', PHP_OS_FAMILY === 'Windows' ? 'NUL' : '/dev/null', 'w']], $tubes);
}
register_shutdown_function(function () use ($serveurs, $tmp) {
    foreach ($serveurs as $s) { proc_terminate($s); proc_close($s); }
    @unlink($tmp);
});
foreach ($ports as $p) {
    for ($i = 0; $i < 100 && !@fsockopen('127.0.0.1', $p, $a, $b, 0.1); $i++) { usleep(50000); }
}
function prepare_appel(int $port, string $m, string $chemin, ?array $corps, string $jeton): CurlHandle
{
    $c = curl_init("http://127.0.0.1:$port$chemin");
    curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_CUSTOMREQUEST => $m, CURLOPT_TIMEOUT => 20,
        CURLOPT_HTTPHEADER => ['Content-Type: application/json', "Authorization: Bearer $jeton"]]);
    if ($corps !== null) { curl_setopt($c, CURLOPT_POSTFIELDS, json_encode($corps)); }
    return $c;
}
function appel(string $m, string $chemin, ?array $corps = null, string $jeton = ''): array
{
    global $ports;
    $c = prepare_appel($ports[0], $m, $chemin, $corps, $jeton);
    $t = curl_exec($c);
    return [curl_getinfo($c, CURLINFO_HTTP_CODE), json_decode((string) $t, true), (string) $t];
}
function simultanes(string $m, string $chemin, array $corps, string $jeton): array
{
    global $ports;
    $multi = curl_multi_init();
    $l = array_map(fn ($p) => prepare_appel($p, $m, $chemin, $corps, $jeton), $ports);
    foreach ($l as $c) { curl_multi_add_handle($multi, $c); }
    do { curl_multi_exec($multi, $actifs); curl_multi_select($multi, 0.1); } while ($actifs);
    return array_map(fn ($c) => [curl_getinfo($c, CURLINFO_HTTP_CODE), json_decode((string) curl_multi_getcontent($c), true)], $l);
}
$n = 0; $ko = 0;
function verifier(string $quoi, bool $ok, mixed $vu = null): void
{
    global $n, $ko;
    $n++;
    if (!$ok) { $ko++; echo "ECHEC  $quoi  ", json_encode($vu, JSON_UNESCAPED_UNICODE), "\n"; }
}

function terminer(): never
{
    global $n, $ko;
    echo $ko ? "$ko échec(s) sur $n\n" : "OK : $n vérifications\n";
    exit($ko ? 1 : 0);
}
