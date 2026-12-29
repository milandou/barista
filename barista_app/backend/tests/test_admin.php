<?php
// php tests/test_admin.php : application d'administration.
declare(strict_types=1);
require __DIR__ . '/outils.php';

/** Envoi d'une photo : corps brut, sans JSON. */
function envoyer(string $chemin, string $octets, string $jeton): array
{
    global $ports, $envoyees;
    $c = curl_init("http://127.0.0.1:{$ports[0]}$chemin");
    curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_POST => true, CURLOPT_POSTFIELDS => $octets, CURLOPT_TIMEOUT => 20,
        CURLOPT_HTTPHEADER => ['Content-Type: application/octet-stream', "Authorization: Bearer $jeton"]]);
    $r = json_decode((string) curl_exec($c), true);
    if (isset($r['image'])) { $envoyees[] = __DIR__ . '/../public/photos/' . basename($r['image']); }
    return [curl_getinfo($c, CURLINFO_HTTP_CODE), $r];
}
$entrer = fn (string $chemin, string $tel, string $mdp) => appel('POST', $chemin, ['telephone' => $tel, 'mot_de_passe' => $mdp]);
$envoyees = []; // fichiers de cette série seulement : le dossier peut servir à d'autres au même moment
$restantes = function () use (&$envoyees) { clearstatcache(); return array_filter($envoyees, 'is_file'); };

// ---------- Accès ----------
Comptes::creer('admin', 'Gérante', '0600000000', 'motdepasse');
$client = appel('POST', '/auth/inscription', ['nom' => 'Alice 100%', 'telephone' => '0611111111', 'mot_de_passe' => 'secret1'])[1]['jeton'];
verifier("un admin n'entre pas par l'application cliente", $entrer('/auth/connexion', '0600000000', 'motdepasse')[0] === 401);
verifier("un client n'entre pas dans l'administration", $entrer('/admin/connexion', '0611111111', 'secret1')[0] === 401);
verifier('rôle non choisi à l\'inscription', appel('POST', '/auth/inscription', ['nom' => 'Pirate', 'telephone' => '0677777777', 'mot_de_passe' => 'secret1', 'role' => 'admin'])[0] === 201
    && $entrer('/admin/connexion', '0677777777', 'secret1')[0] === 401);
[$h, $r] = $entrer('/admin/connexion', '0600000000', 'motdepasse');
verifier('connexion admin', $h === 200, $r);
$a = $r['jeton'];
$routes = ['GET /admin/tableau', 'GET /admin/commandes', 'GET /admin/commandes/CMD-00000000', 'POST /admin/commandes/CMD-00000000/statut', 'POST /admin/commandes/CMD-00000000/livreur',
    'GET /admin/catalogue', 'POST /admin/produits', 'PUT /admin/produits/espresso', 'DELETE /admin/produits/espresso', 'POST /admin/produits/espresso/disponible', 'POST /admin/produits/espresso/photo',
    'DELETE /admin/produits/espresso/photo', 'POST /admin/categories', 'PUT /admin/categories/chaud', 'DELETE /admin/categories/chaud', 'GET /admin/bannieres', 'POST /admin/bannieres', 'POST /admin/bannieres/ordre', 'PUT /admin/bannieres/x', 'DELETE /admin/bannieres/x', 'POST /admin/bannieres/x/photo', 'GET /admin/reglages', 'PUT /admin/reglages',
    'GET /admin/clients', 'GET /admin/livreurs', 'POST /admin/livreurs', 'PUT /admin/livreurs/x', 'POST /admin/utilisateurs/x/actif', 'PUT /admin/mot_de_passe', 'GET /admin/inconnu'];
$fuites = [];
foreach ($routes as $x) {
    [$m, $u] = explode(' ', $x);
    $corps = $m === 'GET' || $m === 'DELETE' ? null : ['nom' => 'x'];
    if (appel($m, $u, $corps, $client)[0] !== 403 || appel($m, $u, $corps)[0] !== 401) { $fuites[] = $x; }
}
verifier('toutes les routes admin fermées aux autres', $fuites === [], $fuites);

// ---------- Livreurs ----------
[$h, $r] = appel('POST', '/admin/livreurs', ['nom' => 'Livreur A', 'telephone' => '0633333333', 'mot_de_passe' => 'motdepasse'], $a);
verifier('livreur créé', $h === 201 && count($r) === 1 && $r[0]['actif'] && !str_contains(json_encode($r), '$2y$'), $r);
$la = $r[0]['id'];
verifier('mot de passe livreur trop court', appel('POST', '/admin/livreurs', ['nom' => 'Livreur B', 'telephone' => '0644444444', 'mot_de_passe' => 'court'], $a)[0] === 422);
$r = appel('POST', '/admin/livreurs', ['nom' => 'Livreur B', 'telephone' => '0644444444', 'mot_de_passe' => 'motdepasse'], $a)[1];
$lb = array_column($r, 'id', 'nom')['Livreur B'];
verifier('téléphone déjà pris', appel('PUT', "/admin/livreurs/$lb", ['nom' => 'Livreur B', 'telephone' => '0633333333'], $a)[0] === 409);
$ja = $entrer('/auth/connexion', '0633333333', 'motdepasse')[1]['jeton'];
appel('PUT', "/admin/livreurs/$la", ['nom' => 'Livreur Alpha', 'telephone' => '0633333333'], $a);
verifier('modifier sans mot de passe le conserve', $entrer('/auth/connexion', '0633333333', 'motdepasse')[0] === 200);

// ---------- Commandes ----------
$adr = appel('POST', '/adresses', ['type' => 'domicile', 'libelle' => 'Maison', 'quartier' => 'Centre', 'detail' => 'Rue 1', 'telephone' => '0611111111'], $client)[1]['id'];
$commander = function (string $cle, string $format = 'croissant-1') use ($client, $adr) {
    $cat = appel('GET', '/catalogue')[1];
    foreach ($cat['produits'] as $p) { foreach ($p['formats'] as $f) { if ($f['id'] === $format) { $prix = Commandes::prix($p, $f, $cat['happy_hour']); } } }
    return appel('POST', '/commandes', ['cle_idempotence' => $cle, 'adresse_id' => $adr, 'paiement' => 'especes', 'note' => 'Sonner', 'total_attendu' => $prix + $cat['livraison']['frais'],
        'lignes' => [['format_id' => $format, 'quantite' => 1]]], $client)[1];
};
$c1 = $commander('cle-000001'); $c2 = $commander('cle-000002'); $ref = $c1['reference'];
[$h, $r, $brut] = appel('GET', '/admin/commandes?statut=actives', null, $a);
verifier('liste des commandes, la plus ancienne en tête', $h === 200 && count($r['commandes']) === 2 && $r['commandes'][0]['client']['nom'] === 'Alice 100%', $r);
$tout = $brut . appel('GET', "/admin/commandes/$ref", null, $a)[2];
verifier('le code PIN ne sort jamais vers l\'admin', !str_contains($tout, "\"{$c1['pin']}\"") && !str_contains($tout, '"pin"') && !str_contains($tout, 'pin_chiffre'));
verifier('recherche', count(appel('GET', '/admin/commandes?q=' . substr($ref, 4), null, $a)[1]['commandes']) === 1
    && count(appel('GET', '/admin/commandes?q=alice', null, $a)[1]['commandes']) === 2 && appel('GET', '/admin/commandes?q=zz', null, $a)[1]['commandes'] === []);
verifier('% et _ cherchés tels quels', count(appel('GET', '/admin/commandes?q=100%25', null, $a)[1]['commandes']) === 2 && appel('GET', '/admin/commandes?q=_', null, $a)[1]['commandes'] === []
    && appel('GET', "/admin/commandes?q='%20OR%201=1", null, $a)[1]['commandes'] === []);
verifier('départ sans livreur refusé', appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'en_livraison'], $a)[0] === 409);
verifier('préparation', appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'en_preparation'], $a)[1]['statut'] === 'en_preparation');
verifier('livreur requis', appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'en_livraison'], $a)[1]['erreur'] === 'livreur_requis');
[$h, $r] = appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'en_livraison', 'livreur_id' => $la], $a);
verifier('départ avec livreur', $h === 200 && $r['livreur']['nom'] === 'Livreur Alpha' && $r['livreur_id'] === $la, $r);
verifier("l'admin ne peut pas déclarer livrée", appel('POST', "/admin/commandes/$ref/statut", ['statut' => 'livree'], $a)[0] === 409);
verifier('un client ne peut pas être livreur', appel('POST', "/admin/commandes/$ref/livreur", ['livreur_id' => $r['client']['id']], $a)[0] === 404);
verifier('livreur occupé non désactivable', appel('POST', "/admin/utilisateurs/$la/actif", ['actif' => false], $a)[0] === 409);
verifier('changement de livreur', appel('POST', "/admin/commandes/$ref/livreur", ['livreur_id' => $lb], $a)[1]['livreur']['nom'] === 'Livreur B');
verifier("l'ancien livreur ne peut plus valider", appel('POST', "/livraisons/$ref/valider", ['pin' => $c1['pin']], $ja)[0] === 404);
verifier('désactivation', appel('POST', "/admin/utilisateurs/$la/actif", ['actif' => false], $a)[0] === 200
    && appel('POST', "/livraisons/$ref/valider", ['pin' => $c1['pin']], $ja)[0] === 401 && $entrer('/auth/connexion', '0633333333', 'motdepasse')[1]['erreur'] === 'compte_desactive');
verifier('livreur désactivé non attribuable', appel('POST', "/admin/commandes/$ref/livreur", ['livreur_id' => $la], $a)[0] === 404);
verifier('un admin ne se désactive pas ainsi', appel('POST', '/admin/utilisateurs/' . requete("SELECT id FROM utilisateurs WHERE role='admin'")->fetchColumn() . '/actif', ['actif' => false], $a)[0] === 404);
$jb = $entrer('/auth/connexion', '0644444444', 'motdepasse')[1]['jeton'];
verifier('remise par le nouveau livreur', appel('POST', "/livraisons/$ref/valider", ['pin' => $c1['pin']], $jb)[0] === 200);
verifier('commande terminée non attribuable', appel('POST', "/admin/commandes/$ref/livreur", ['livreur_id' => $lb], $a)[0] === 409);
verifier('annulation', appel('POST', "/admin/commandes/{$c2['reference']}/statut", ['statut' => 'annulee'], $a)[1]['statut'] === 'annulee');
$t = appel('GET', '/admin/tableau', null, $a)[1];
$j = end($t['semaine']);
verifier('tableau de bord', count($t['semaine']) === 7 && $j['encaisse'] === 2000 && $j['livrees'] === 1 && $j['commandes'] === 1 && $t['statuts'] === ['confirmee' => 0, 'en_preparation' => 0, 'en_livraison' => 0]
    && $t['meilleurs'][0]['id'] === 'croissant' && $t['meilleurs'][0]['quantite'] === 1, $t);
[$h, $r] = appel('GET', '/admin/clients?q=0611', null, $a);
verifier('clients', $h === 200 && $r['clients'][0]['commandes'] === 1 && $r['clients'][0]['depense'] === 2000, $r);
verifier('commandes d\'un client', count(appel('GET', '/admin/commandes?client=' . $r['clients'][0]['id'], null, $a)[1]['commandes']) === 2);

// ---------- Produits ----------
$cat = appel('GET', '/admin/catalogue', null, $a)[1];
$produit = fn (string $id) => array_column(appel('GET', '/catalogue')[1]['produits'], null, 'id')[$id] ?? null;
$sansBruit = fn (array $p) => array_diff_key($p, ['commandes' => 1]);
foreach ($cat['produits'] as $p) {
    [$h, $r] = appel('PUT', "/admin/produits/{$p['id']}", $p, $a);
    if ($h !== 200 || $sansBruit($r) != $sansBruit($p)) { verifier("réenregistrer {$p['id']} ne change rien", false, $r); }
}
verifier('catalogue inchangé après réenregistrement', array_map($sansBruit, appel('GET', '/admin/catalogue', null, $a)[1]['produits']) == array_map($sansBruit, $cat['produits']));
$neuf = ['nom' => 'Chocolat', 'marque' => 'Barista', 'categorie' => 'chaud', 'description' => 'Cacao', 'visuel' => 'mocha', 'notes' => ['Doux'], 'nouveau' => true, 'remise' => 0, 'disponible' => true,
    'formats' => [['nom' => 'Moyen', 'volume' => '25 cl', 'unites' => 1, 'prix' => 3000, 'disponible' => true], ['nom' => 'Grand', 'volume' => '35 cl', 'unites' => 1, 'prix' => 4000, 'disponible' => true]]];
[$h, $r] = appel('POST', '/admin/produits', $neuf, $a);
verifier('produit créé et visible par les clients', $h === 201 && $produit($r['id'])['nom'] === 'Chocolat', $r);
$id = $r['id'];
$r['formats'][0]['prix'] = 3200; array_pop($r['formats']);
[$h, $r2] = appel('PUT', "/admin/produits/$id", $r, $a);
verifier('prix modifié, format retiré, identifiant conservé', $h === 200 && count($r2['formats']) === 1 && $r2['formats'][0]['prix'] === 3200 && $r2['formats'][0]['id'] === $r['formats'][0]['id'], $r2);
verifier('saisies refusées', array_unique(array_map(fn ($x) => appel('POST', '/admin/produits', $x + $neuf, $a)[0],
    [['nom' => ''], ['categorie' => 'x'], ['remise' => 95], ['formats' => []], ['formats' => [['nom' => 'M', 'volume' => '1', 'unites' => 1, 'prix' => 0]]], ['formats' => 'x'], ['visuel' => '../x']])) === [422]);
verifier("format d'un autre produit refusé", appel('PUT', "/admin/produits/$id", ['formats' => [['id' => 'espresso-simple'] + $neuf['formats'][0]]] + $r2, $a)[0] === 422 && count($produit('espresso')['formats']) === 2);
[$h, $pack] = appel('POST', '/admin/produits', ['nom' => 'Pack Test', 'categorie' => 'pack', 'contenu' => [['format_id' => $r2['formats'][0]['id'], 'quantite' => 2], ['format_id' => 'croissant-1', 'quantite' => 1]]] + $neuf, $a);
verifier('pack créé', $h === 201 && array_column($pack['contenu'], 'nom') === ['Chocolat 25 cl', 'Croissant'], $pack);
verifier('pack dans un pack refusé', appel('PUT', "/admin/produits/$id", ['contenu' => [['format_id' => $pack['formats'][0]['id'], 'quantite' => 1]]] + $r2, $a)[0] >= 409);
verifier('produit contenu dans un pack non supprimable', appel('DELETE', "/admin/produits/$id", null, $a)[1]['erreur'] === 'format_utilise' && $produit($id) !== null);
verifier('indisponible en un geste', appel('POST', "/admin/produits/$id/disponible", ['disponible' => false], $a)[1]['disponible'] === false && $produit($id)['disponible'] === false);

// ---------- Photos ----------
$png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
[$h, $r] = envoyer("/admin/produits/$id/photo", $png, $a);
verifier('photo enregistrée', $h === 200 && preg_match('#^http://127\.0\.0\.1:\d+/photos/[a-f0-9]{32}\.png$#', (string) $r['image']) === 1, $r);
verifier('photo servie aux clients', $produit($id)['image'] === $r['image'] && file_get_contents($r['image']) === $png);
$ancienne = __DIR__ . '/../public/photos/' . basename($r['image']);
verifier('modifier le produit garde la photo', appel('PUT', "/admin/produits/$id", $r2, $a)[1]['image'] === $r['image']);
verifier('faux fichiers refusés', envoyer("/admin/produits/$id/photo", '<?php echo 1;', $a)[0] === 422 && envoyer("/admin/produits/$id/photo", '', $a)[0] === 422
    && envoyer("/admin/produits/$id/photo", $png . str_repeat('x', 5 * 1024 * 1024), $a)[0] === 422 && envoyer("/admin/produits/$id/photo", $png, $client)[0] === 403);
envoyer("/admin/produits/$id/photo", $png, $a);
verifier('ancienne photo effacée', !is_file($ancienne));
appel('POST', "/admin/produits/$id/disponible", ['disponible' => true], $a);
$c3 = $commander('cle-000003', $r2['formats'][0]['id']);
verifier('photo dans la commande', str_starts_with((string) $c3['lignes'][0]['image'], 'http://') && str_contains(requete('SELECT donnees FROM commande_lignes WHERE format_id = ?', [$r2['formats'][0]['id']])->fetchColumn(), '"photos'), $c3);
verifier('suppression pack puis produit', appel('DELETE', "/admin/produits/{$pack['id']}", null, $a)[0] === 200 && appel('DELETE', "/admin/produits/$id", null, $a)[0] === 200 && $produit($id) === null);
verifier('aucune photo orpheline', $envoyees !== [] && $restantes() === []);
verifier('historique intact après suppression', appel('GET', "/commandes/{$c3['reference']}", null, $client)[1]['lignes'][0]['nom'] === 'Chocolat');

// ---------- Catégories et réglages ----------
$r = appel('POST', '/admin/categories', ['nom' => 'Thés', 'icone' => 'chaud'], $a)[1];
$idc = end($r)['id'];
verifier('catégorie ajoutée puis renommée', array_column(appel('PUT', "/admin/categories/$idc", ['nom' => 'Thé', 'icone' => 'chaud'], $a)[1], 'nom', 'id')[$idc] === 'Thé');
verifier('catégorie utilisée non supprimable', appel('DELETE', '/admin/categories/chaud', null, $a)[0] === 409);
$hh = ['actif' => true, 'debut' => 8, 'fin' => 10, 'remise' => 30, 'categories' => ['chaud', $idc]];
[$h, $r] = appel('PUT', '/admin/reglages', ['happy_hour' => $hh, 'frais_livraison' => 1000], $a);
$cat = appel('GET', '/catalogue')[1];
verifier('réglages appliqués aux clients', $h === 200 && $cat['happy_hour']['remise'] === 30 && $cat['happy_hour']['fin'] === 10 && $cat['livraison']['frais'] === 1000 && !isset($cat['happy_hour']['actif']), $r);
appel('DELETE', "/admin/categories/$idc", null, $a);
verifier('catégorie supprimée, retirée du Happy Hour', appel('GET', '/admin/reglages', null, $a)[1]['happy_hour']['categories'] === ['chaud']);
verifier('Happy Hour incohérent refusé', array_unique(array_map(fn ($x) => appel('PUT', '/admin/reglages', ['happy_hour' => $x + $hh, 'frais_livraison' => 0], $a)[0], [['fin' => 8], ['remise' => 0], ['categories' => []], ['debut' => '8']])) === [422]);
appel('PUT', '/admin/reglages', ['happy_hour' => ['actif' => false, 'debut' => 0, 'fin' => 24, 'remise' => 50, 'categories' => ['snack']], 'frais_livraison' => 0], $a);
verifier('Happy Hour coupé : prix plein', $commander('cle-000004')['total'] === 1500 && appel('GET', '/catalogue')[1]['happy_hour']['fin'] === 0);

// ---------- Carrousel ----------
$carrousel = fn () => appel('GET', '/catalogue')[1]['bannieres'];
$b0 = appel('GET', '/admin/bannieres', null, $a)[1];
verifier('bannières de départ', array_column($b0, 'id') === ['cafe-du-jour', 'nouveau-mocha', 'happy-hour'] && $b0[0]['actif'] === true && $carrousel()[0]['image'] === 'assets/images/banner.webp', $b0);
$b = ['sur_titre' => 'Dès 7 h', 'titre' => 'Pack du matin', 'badge' => '', 'bouton' => 'Voir', 'lien_type' => 'produit', 'lien_id' => 'pack-matin', 'actif' => true];
[$h, $r] = appel('POST', '/admin/bannieres', $b, $a);
$idb = $r['id'];
verifier('bannière créée, cachée tant que sans image', $h === 201 && $r['image'] === null && $r['titre'] === 'Pack du matin' && count($carrousel()) === 3, $r);
$r = envoyer("/admin/bannieres/$idb/photo", $png, $a)[1];
verifier('image de bannière servie aux clients', count($carrousel()) === 4 && $carrousel()[3]['image'] === $r['image'] && file_get_contents($r['image']) === $png && !isset($carrousel()[3]['actif']), $r);
$ancienne = __DIR__ . '/../public/photos/' . basename($r['image']);
verifier('image invalide refusée, ancienne gardée', envoyer("/admin/bannieres/$idb/photo", '<?php echo 1;', $a)[0] === 422 && is_file($ancienne));
envoyer("/admin/bannieres/$idb/photo", $png, $a);
clearstatcache();
verifier('image remplacée, ancienne effacée', !is_file($ancienne));
$r = appel('PUT', "/admin/bannieres/$idb", ['titre' => 'Pack « Réveil »', 'badge' => 'Offre'] + $b, $a)[1];
verifier('textes modifiés, image gardée', $carrousel()[3]['titre'] === 'Pack « Réveil »' && $carrousel()[3]['badge'] === 'Offre' && $r['image'] !== null, $r);
verifier('bannières invalides refusées', array_unique(array_map(fn ($x) => appel('PUT', "/admin/bannieres/$idb", $x + $b, $a)[0],
    [['titre' => ''], ['titre' => str_repeat('a', 61)], ['lien_type' => 'https://exemple.com'], ['lien_id' => 'inconnu'], ['lien_type' => 'categorie'], ['badge' => str_repeat('a', 21)]])) === [422]);
$ordre = [$idb, 'happy-hour', 'cafe-du-jour', 'nouveau-mocha'];
verifier('ordre changé', appel('POST', '/admin/bannieres/ordre', ['ids' => $ordre], $a)[0] === 200 && array_column($carrousel(), 'id') === $ordre);
verifier('ordre incomplet refusé', array_unique(array_map(fn ($x) => appel('POST', '/admin/bannieres/ordre', ['ids' => $x], $a)[0],
    [[$idb], [$idb, $idb, 'happy-hour', 'mocha'], [[], 1, 2, 3]])) === [409] && array_column($carrousel(), 'id') === $ordre);
appel('PUT', '/admin/bannieres/cafe-du-jour', ['actif' => false] + $b0[0], $a);
verifier('bannière masquée', !in_array('cafe-du-jour', array_column($carrousel(), 'id'), true) && count(appel('GET', '/admin/bannieres', null, $a)[1]) === 4);
appel('DELETE', '/admin/produits/mocha', null, $a);
$r = array_column(appel('GET', '/admin/bannieres', null, $a)[1], null, 'id')['nouveau-mocha'];
verifier('produit supprimé : sa bannière est masquée', !$r['actif'] && $r['lien_type'] === 'catalogue' && $r['lien_id'] === '', $r);
for ($i = 0; $i < 7; $i++) { $h = appel('POST', '/admin/bannieres', $b, $a)[0]; }
verifier('dix bannières au plus', $h === 409 && count(appel('GET', '/admin/bannieres', null, $a)[1]) === 10);
verifier('bannière supprimée avec son image', appel('DELETE', "/admin/bannieres/$idb", null, $a)[0] === 200 && appel('DELETE', "/admin/bannieres/$idb", null, $a)[0] === 404
    && $envoyees !== [] && $restantes() === []);
exec(escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__DIR__ . '/../bin/installer.php'));
verifier('réinstaller ne ressuscite rien', count(appel('GET', '/admin/bannieres', null, $a)[1]) === 9);

bdd()->exec('DROP TABLE bannieres'); // base installée avant le carrousel, produit Mocha déjà supprimé
exec(escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__DIR__ . '/../bin/installer.php'));
verifier('mise à jour d\'une ancienne base', array_column(appel('GET', '/admin/bannieres', null, $a)[1], 'actif', 'id') === ['cafe-du-jour' => true, 'nouveau-mocha' => false, 'happy-hour' => true]);

// ---------- Catalogue d'exemple entièrement vidé ----------
appel('PUT', '/admin/reglages', ['happy_hour' => $hh = ['categories' => ['chaud']] + $hh, 'frais_livraison' => 0], $a);
$avant = appel('GET', '/catalogue')[1];
foreach (['pack', 'autres'] as $tour) { // les packs d'abord : ils retiennent leurs produits
    foreach (appel('GET', '/admin/catalogue', null, $a)[1]['produits'] as $p) {
        if ($tour === 'autres' || !empty($p['contenu'])) { appel('DELETE', "/admin/produits/{$p['id']}", null, $a); }
    }
}
foreach ($avant['categories'] as $x) { appel('DELETE', "/admin/categories/{$x['id']}", null, $a); }
$cat = appel('GET', '/catalogue')[1];
verifier('catalogue vide : Happy Hour coupé faute de catégorie', $avant['happy_hour']['remise'] === 30 && $cat['produits'] === [] && $cat['categories'] === [] && $cat['happy_hour']['remise'] === 0
    && appel('GET', '/admin/reglages', null, $a)[1]['happy_hour']['actif'] === false, $cat);
exec(escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__DIR__ . '/../bin/installer.php'));
verifier("réinstaller ne remet pas le catalogue d'exemple", appel('GET', '/catalogue')[1]['produits'] === [] && appel('GET', '/catalogue')[1]['categories'] === []);

// ---------- Compte ----------
$autre = $entrer('/admin/connexion', '0600000000', 'motdepasse')[1]['jeton'];
verifier('mot de passe actuel exigé', appel('PUT', '/admin/mot_de_passe', ['actuel' => 'faux', 'nouveau' => 'nouveau-mdp'], $a)[0] === 422);
verifier('mot de passe changé, autres sessions fermées', appel('PUT', '/admin/mot_de_passe', ['actuel' => 'motdepasse', 'nouveau' => 'nouveau-mdp'], $a)[0] === 200
    && appel('GET', '/admin/tableau', null, $a)[0] === 200 && appel('GET', '/admin/tableau', null, $autre)[0] === 401 && $entrer('/admin/connexion', '0600000000', 'nouveau-mdp')[0] === 200);
terminer();
