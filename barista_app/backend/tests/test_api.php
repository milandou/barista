<?php
// php tests/test_api.php : parcours client et remise par code PIN.
declare(strict_types=1);
require __DIR__ . '/outils.php';

$env = lire_env(__DIR__ . '/../.env.example');
verifier('.env.example lisible', str_starts_with($env['BDD_DSN'] ?? '', 'mysql:') && ($env['FUSEAU'] ?? '') === 'Africa/Brazzaville', $env);
[$h, $r] = appel('POST', '/auth/inscription', ['nom' => 'Cliente Test', 'telephone' => '06 11 11 11 11', 'mot_de_passe' => 'secret1']);
verifier('inscription', $h === 201 && strlen($r['jeton']) === 64 && !isset($r['utilisateur']['mot_de_passe']), $r);
$a = $r['jeton'];
verifier('doublon téléphone', appel('POST', '/auth/inscription', ['nom' => 'Xx', 'telephone' => '0611111111', 'mot_de_passe' => 'secret1'])[0] === 409);
[, $r] = appel('POST', '/auth/inscription', ['nom' => 'Autre', 'telephone' => '0622222222', 'mot_de_passe' => 'secret2']);
$b = $r['jeton'];
verifier('mauvais mot de passe', appel('POST', '/auth/connexion', ['telephone' => '0611111111', 'mot_de_passe' => 'faux'])[0] === 401);
verifier('connexion', appel('POST', '/auth/connexion', ['telephone' => '0611111111', 'mot_de_passe' => 'secret1'])[0] === 200);
for ($i = 0; $i < 8; $i++) { appel('POST', '/auth/connexion', ['telephone' => '0699999999', 'mot_de_passe' => 'x']); }
verifier('limitation des connexions', appel('POST', '/auth/connexion', ['telephone' => '0699999999', 'mot_de_passe' => 'x'])[0] === 429);
verifier('sans jeton', appel('GET', '/commandes')[0] === 401);
verifier('json invalide / route inconnue', appel('GET', '/inconnu')[0] === 404);
[$h, $r] = appel('PUT', '/profil', ['nom' => 'Cliente', 'telephone' => '0611111111', 'email' => 'c@example.com'], $a);
verifier('profil', $h === 200 && $r['email'] === 'c@example.com', $r);

$adr = ['type' => 'domicile', 'libelle' => 'Maison', 'quartier' => 'Centre', 'detail' => 'Rue 1, portail bleu', 'telephone' => '0611111111'];
[$h, $r] = appel('POST', '/adresses', $adr, $a);
verifier('adresse', $h === 201, $r);
$adrId = $r['id'];
verifier("adresse d'autrui non modifiable", appel('PUT', "/adresses/$adrId", $adr, $b)[0] === 404);
appel('DELETE', "/adresses/$adrId", null, $b);
verifier("adresse d'autrui non supprimable", count(appel('GET', '/adresses', null, $a)[1]) === 1);

$cat = appel('GET', '/catalogue')[1];
$attendu = json_decode((string) file_get_contents(__DIR__ . '/../data/catalogue.json'), true);
foreach ($attendu['produits'] as &$p) { $p['commandes'] = 0; }
unset($p);
verifier('catalogue lu en base, identique au fichier de départ', array_intersect_key($cat, $attendu) == $attendu, $cat);
verifier('catalogue non réimporté', Catalogue::importer() === false);
requete("UPDATE formats SET prix = 1600 WHERE id = 'croissant-1'");
$prixCroissant = fn () => array_column(array_merge(...array_column(appel('GET', '/catalogue')[1]['produits'], 'formats')), 'prix', 'id')['croissant-1'];
verifier('prix modifié en base visible aussitôt', $prixCroissant() === 1600);
requete("UPDATE formats SET prix = 1500 WHERE id = 'croissant-1'");
$trouver = function (string $fid) use ($cat) { foreach ($cat['produits'] as $p) { foreach ($p['formats'] as $f) { if ($f['id'] === $fid) { return Commandes::prix($p, $f, $cat['happy_hour']); } } } };
$total = 2 * $trouver('cold-brew-33x4') + $trouver('croissant-1') + 500;
$cmd = fn (string $cle, array $plus = []) => $plus + ['cle_idempotence' => $cle, 'adresse_id' => $adrId, 'paiement' => 'especes', 'note' => '', 'total_attendu' => $total,
    'lignes' => [['format_id' => 'cold-brew-33x4', 'quantite' => 2], ['format_id' => 'croissant-1', 'quantite' => 1]]];
verifier('total falsifié refusé', appel('POST', '/commandes', $cmd('cle-00000', ['total_attendu' => 1]), $a)[1]['erreur'] === 'total_modifie');
verifier('quantité négative refusée', appel('POST', '/commandes', $cmd('cle-00001', ['lignes' => [['format_id' => 'croissant-1', 'quantite' => -3]]]), $a)[0] === 422);
verifier('rupture refusée', appel('POST', '/commandes', $cmd('cle-00002', ['lignes' => [['format_id' => 'cold-brew-33x6', 'quantite' => 1]]]), $a)[1]['erreur'] === 'article_indisponible');
verifier("adresse d'autrui refusée", appel('POST', '/commandes', $cmd('cle-00003'), $b)[0] === 404);
$l = simultanes('POST', '/commandes', $cmd('cle-abcdef'), $a);
verifier('6 envois simultanés = 1 commande', count(array_unique(array_map(fn ($x) => $x[1]['reference'] ?? $x[0], $l))) === 1, $l);
$c1 = $l[0][1];
verifier('commande confirmée avec PIN à 6 chiffres', $c1['statut'] === 'confirmee' && preg_match('/^\d{6}$/', (string) $c1['pin']) === 1 && $c1['total'] === $total, $c1);
$ref = $c1['reference']; $pin = $c1['pin'];
verifier("PIN invisible pour un autre client", appel('GET', "/commandes/$ref", null, $b)[0] === 404);
$ligne = requete('SELECT * FROM commandes WHERE reference = ?', [$ref])->fetch();
verifier('PIN absent en clair de la base', !str_contains(json_encode($ligne), "\"$pin\""));

$l1 = Comptes::creer('livreur', 'Livreur A', '0633333333', 'motdepasse'); Comptes::creer('livreur', 'Livreur B', '0644444444', 'motdepasse');
$ja = appel('POST', '/auth/connexion', ['telephone' => '0633333333', 'mot_de_passe' => 'motdepasse'])[1]['jeton'];
$jb = appel('POST', '/auth/connexion', ['telephone' => '0644444444', 'mot_de_passe' => 'motdepasse'])[1]['jeton'];
$val = fn (string $p, string $j, ?string $r = null) => appel('POST', '/livraisons/' . ($r ?? $ref) . '/valider', ['pin' => $p], $j);
verifier('client ne peut pas valider', $val($pin, $a)[0] === 403);
verifier('livreur non attribué refusé', $val($pin, $ja)[0] === 404);
Commandes::avancer($ref, 'en_preparation', '0633333333');
verifier('validation avant départ refusée', $val($pin, $ja)[1]['erreur'] === 'statut_invalide');
try { Commandes::avancer($ref, 'livree'); verifier('livree sans PIN', false); } catch (ErreurApi) { verifier('livree sans PIN', true); }
Commandes::avancer($ref, 'en_livraison');
$c = appel('GET', "/commandes/$ref", null, $a)[1];
verifier('livreur visible par le client', $c['livreur']['nom'] === 'Livreur A' && count($c['evenements']) === 3, $c);
verifier('autre livreur refusé', $val($pin, $jb)[0] === 404);
$faux = $pin === '000000' ? '000001' : '000000';
[$h, $r, $brut] = $val($faux, $ja);
verifier('code erroné', $h === 422 && $r['essais_restants'] === 4 && !str_contains($brut, $pin), $r);
$l = simultanes('POST', "/livraisons/$ref/valider", ['pin' => $faux], $ja);
$codes = array_count_values(array_column($l, 0));
verifier('quota respecté en parallèle', ($codes[422] ?? 0) === 4 && ($codes[423] ?? 0) === 2, $codes);
verifier('bon code bloqué après 5 erreurs', $val($pin, $ja)[0] === 423);
requete('UPDATE commandes SET pin_bloque_jusqua = ? WHERE reference = ?', [time() - 1, $ref]);
$l = array_count_values(array_column(simultanes('POST', "/livraisons/$ref/valider", ['pin' => $pin], $ja), 0));
verifier('une seule validation réussit', ($l[200] ?? 0) === 1 && array_sum($l) === 6, $l);
verifier('code non réutilisable', $val($pin, $ja)[1]['erreur'] === 'pin_deja_utilise');
$c = appel('GET', "/commandes/$ref", null, $a)[1];
verifier('commande livrée, PIN effacé', $c['statut'] === 'livree' && $c['pin'] === null, $c);
$c2 = appel('POST', '/commandes', $cmd('cle-seconde'), $a)[1];
Commandes::avancer($c2['reference'], 'en_preparation', '0633333333'); Commandes::avancer($c2['reference'], 'en_livraison');
if ($c2['pin'] !== $pin) { verifier("ancien PIN refusé sur une autre commande", $val($pin, $ja, $c2['reference'])[0] === 422); }
Commandes::avancer($c2['reference'], 'annulee');
verifier('PIN annulé avec la commande', appel('GET', "/commandes/{$c2['reference']}", null, $a)[1]['pin'] === null);
$ventes = array_column(appel('GET', '/catalogue')[1]['produits'], 'commandes', 'id');
verifier('ventes réelles, hors annulation', $ventes['cold-brew'] === 2 && $ventes['croissant'] === 1 && $ventes['espresso'] === 0, $ventes);
verifier('historique', count(appel('GET', '/commandes', null, $a)[1]) === 2 && appel('GET', '/commandes', null, $b)[1] === []);
appel('POST', '/auth/deconnexion', [], $a);
verifier('jeton révoqué', appel('GET', '/profil', null, $a)[0] === 401);
terminer();
