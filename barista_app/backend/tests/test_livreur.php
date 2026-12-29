<?php
// php tests/test_livreur.php : application livreur.
declare(strict_types=1);
require __DIR__ . '/outils.php';

$entrer = fn (string $chemin, string $tel) => appel('POST', $chemin, ['telephone' => $tel, 'mot_de_passe' => 'motdepasse']);
Comptes::creer('admin', 'Gérante', '0600000000', 'motdepasse');
Comptes::creer('livreur', 'Livreur A', '0633333333', 'motdepasse');
Comptes::creer('livreur', 'Livreur B', '0644444444', 'motdepasse');
Comptes::creer('client', 'Alice', '0611111111', 'motdepasse');
$client = $entrer('/auth/connexion', '0611111111')[1]['jeton'];
$admin = $entrer('/admin/connexion', '0600000000')[1]['jeton'];

// ---------- Accès ----------
verifier("client et admin n'entrent pas dans l'application livreur", $entrer('/livreur/connexion', '0611111111')[0] === 401 && $entrer('/livreur/connexion', '0600000000')[0] === 401);
[$h, $r] = $entrer('/livreur/connexion', '0633333333');
verifier('connexion livreur', $h === 200 && $r['utilisateur']['nom'] === 'Livreur A', $r);
$ja = $r['jeton'];
$jb = $entrer('/livreur/connexion', '0644444444')[1]['jeton'];
verifier("un livreur n'entre pas dans l'administration", $entrer('/admin/connexion', '0633333333')[0] === 401 && appel('GET', '/admin/tableau', null, $ja)[0] === 403);
$fuites = [];
foreach (['GET /livraisons', 'GET /livraisons/terminees', 'GET /livraisons/CMD-00000000', 'POST /livraisons/CMD-00000000/depart', 'POST /livraisons/CMD-00000000/valider',
    'GET /livreur/bilan', 'PUT /livreur/mot_de_passe', 'GET /livreur/inconnu'] as $x) {
    [$m, $u] = explode(' ', $x);
    foreach ([[$client, 403], [$admin, 403], ['', 401]] as [$j, $attendu]) {
        if (appel($m, $u, $m === 'GET' ? null : [], $j)[0] !== $attendu) { $fuites[] = $x; }
    }
}
verifier('routes livreur fermées aux autres', $fuites === [], $fuites);

// ---------- Commandes confiées ----------
$adr = appel('POST', '/adresses', ['type' => 'domicile', 'libelle' => 'Maison', 'quartier' => 'Centre', 'detail' => 'Portail bleu', 'telephone' => '0699999999'], $client)[1]['id'];
$commander = fn (string $cle, string $paiement = 'especes') => appel('POST', '/commandes', ['cle_idempotence' => $cle, 'adresse_id' => $adr, 'paiement' => $paiement, 'note' => 'Sonner',
    'total_attendu' => 1500 + 500, 'lignes' => [['format_id' => 'croissant-1', 'quantite' => 1]]], $client)[1];
$refs = fn (string $j) => array_column(appel('GET', '/livraisons', null, $j)[1], 'reference');
$c = $commander('cle-000001');
$ref = $c['reference'];
verifier('commande non confiée invisible', $refs($ja) === [] && appel('GET', "/livraisons/$ref", null, $ja)[0] === 404);
$ida = requete("SELECT id FROM utilisateurs WHERE telephone = '0633333333'")->fetchColumn();
$idb = requete("SELECT id FROM utilisateurs WHERE telephone = '0644444444'")->fetchColumn();
appel('POST', "/admin/commandes/$ref/livreur", ['livreur_id' => $ida], $admin);
[$h, $l, $brut] = appel('GET', '/livraisons', null, $ja);
verifier('commande visible du seul livreur choisi', $refs($ja) === [$ref] && $refs($jb) === [], $l);
verifier('contact et adresse, jamais le PIN', $l[0]['client'] === ['nom' => 'Alice', 'telephone' => '0611111111'] && $l[0]['adresse']['detail'] === 'Portail bleu' && $l[0]['note'] === 'Sonner'
    && $l[0]['total'] === 2000 && !isset($l[0]['pin']) && !str_contains($brut, $c['pin']) && !str_contains($brut, 'pin_chiffre'), $l);
verifier('départ impossible avant la préparation', appel('POST', "/livraisons/$ref/depart", [], $ja)[1]['erreur'] === 'statut_invalide');
appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'en_preparation'], $admin);
verifier('un autre livreur ne peut pas partir', appel('POST', "/livraisons/$ref/depart", [], $jb)[0] === 404);
[$h, $r] = appel('POST', "/livraisons/$ref/depart", [], $ja);
verifier('départ, vu par le client', $h === 200 && $r['statut'] === 'en_livraison' && appel('GET', "/commandes/$ref", null, $client)[1]['statut'] === 'en_livraison', $r);
verifier('second départ sans effet', appel('POST', "/livraisons/$ref/depart", [], $ja)[0] === 200 && (int) requete('SELECT COUNT(*) FROM commande_evenements e JOIN commandes c ON c.id = e.commande_id WHERE c.reference = ?', [$ref])->fetchColumn() === 3);

// ---------- Code ----------
$faux = $c['pin'] === '000000' ? '000001' : '000000';
for ($i = 0; $i < 5; $i++) { $r = appel('POST', "/livraisons/$ref/valider", ['pin' => $faux], $ja)[1]; }
$attente = appel('GET', "/livraisons/$ref", null, $ja)[1]['pin_attente'];
verifier('blocage annoncé avec son attente', $r['essais_restants'] === 0 && $attente > 890 && $attente <= 900, $attente);
requete('UPDATE commandes SET pin_bloque_jusqua = ? WHERE reference = ?', [time() - 1, $ref]);
verifier('remise confirmée', appel('POST', "/livraisons/$ref/valider", ['pin' => $c['pin']], $ja)[0] === 200 && $refs($ja) === []);
$t = appel('GET', '/livraisons/terminees', null, $ja)[1];
verifier('coordonnées retirées une fois livrée', $t['suite'] === false && count($t['commandes']) === 1 && !str_contains(json_encode($t), '0611111111') && !str_contains(json_encode($t), '0699999999')
    && !str_contains(json_encode($t), 'Portail') && $t['commandes'][0]['adresse']['quartier'] === 'Centre', $t);

// ---------- Changements par la boutique ----------
$c2 = $commander('cle-000002', 'mobile_money');
appel('POST', "/admin/commandes/{$c2['reference']}/statut", ['statut' => 'en_preparation'], $admin);
appel('POST', "/admin/commandes/{$c2['reference']}/livreur", ['livreur_id' => $ida], $admin);
appel('POST', "/admin/commandes/{$c2['reference']}/livreur", ['livreur_id' => $idb], $admin);
verifier('commande confiée à un autre', $refs($ja) === [] && $refs($jb) === [$c2['reference']] && appel('POST', "/livraisons/{$c2['reference']}/depart", [], $ja)[0] === 404);
appel('POST', "/livraisons/{$c2['reference']}/depart", [], $jb);
appel('POST', "/livraisons/{$c2['reference']}/valider", ['pin' => $c2['pin']], $jb);
$c3 = $commander('cle-000003');
appel('POST', "/admin/commandes/{$c3['reference']}/livreur", ['livreur_id' => $ida], $admin);
appel('POST', "/admin/commandes/{$c3['reference']}/statut", ['statut' => 'annulee'], $admin);
verifier('commande annulée : plus à livrer, départ refusé', $refs($ja) === [] && appel('GET', "/livraisons/{$c3['reference']}", null, $ja)[1]['statut'] === 'annulee'
    && appel('POST', "/livraisons/{$c3['reference']}/depart", [], $ja)[0] === 409);

// ---------- Bilan et compte ----------
$b = appel('GET', '/livreur/bilan', null, $ja)[1];
verifier('bilan du jour, hors annulation', $b === ['livrees_jour' => 1, 'encaisse_jour' => ['especes' => 2000], 'livrees_total' => 1], $b);
verifier('bilan de chacun', appel('GET', '/livreur/bilan', null, $jb)[1]['encaisse_jour'] === ['mobile_money' => 2000]);
requete('UPDATE commandes SET pin_utilise_le = pin_utilise_le - 2 * 86400 WHERE reference = ?', [$ref]);
[, $b, $brut] = appel('GET', '/livreur/bilan', null, $ja);
verifier('bilan remis à zéro le lendemain', $b['livrees_jour'] === 0 && str_contains($brut, '"encaisse_jour":{}') && $b['livrees_total'] === 1, $b);
verifier('mot de passe changé', appel('PUT', '/livreur/mot_de_passe', ['actuel' => 'faux', 'nouveau' => 'nouveau-mdp'], $ja)[0] === 422
    && appel('PUT', '/livreur/mot_de_passe', ['actuel' => 'motdepasse', 'nouveau' => 'nouveau-mdp'], $ja)[0] === 200 && $entrer('/livreur/connexion', '0633333333')[0] === 401);
appel('POST', "/admin/utilisateurs/$idb/actif", ['actif' => false], $admin);
verifier('livreur désactivé : session fermée', appel('GET', '/livraisons', null, $jb)[0] === 401);
terminer();
