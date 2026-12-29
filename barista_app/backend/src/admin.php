<?php
declare(strict_types=1);

/** Fonctions réservées à l'application d'administration. Le code PIN n'y apparaît jamais. */
final class Admin
{
    private const PAGE = 30;

    private static function fuseau(): DateTimeZone
    {
        return new DateTimeZone(config('FUSEAU', 'Africa/Brazzaville'));
    }

    // ---------- Tableau de bord ----------
    public static function tableau(): array
    {
        $aujourdhui = new DateTimeImmutable('today', self::fuseau());
        $semaine = [];
        for ($i = 6; $i >= 0; $i--) {
            $j = $aujourdhui->modify("-$i days");
            $fin = $j->modify('+1 day')->getTimestamp();
            // Paiement à la remise : une vente n'est encaissée qu'une fois la commande livrée.
            $v = requete("SELECT COUNT(*) n, COALESCE(SUM(total), 0) t FROM commandes
                          WHERE statut = 'livree' AND pin_utilise_le >= ? AND pin_utilise_le < ?", [$j->getTimestamp(), $fin])->fetch();
            $n = requete("SELECT COUNT(*) FROM commandes WHERE statut <> 'annulee' AND cree_le >= ? AND cree_le < ?",
                [$j->getTimestamp(), $fin])->fetchColumn();
            $semaine[] = ['date' => $j->format('Y-m-d'), 'encaisse' => (int) $v['t'], 'livrees' => (int) $v['n'], 'commandes' => (int) $n];
        }
        $statuts = requete("SELECT statut, COUNT(*) FROM commandes WHERE statut IN ('confirmee','en_preparation','en_livraison')
                            GROUP BY statut")->fetchAll(PDO::FETCH_KEY_PAIR);
        $top = requete("SELECT l.produit_id, SUM(l.quantite) q FROM commande_lignes l JOIN commandes c ON c.id = l.commande_id
                        WHERE c.statut <> 'annulee' AND c.cree_le >= ? GROUP BY l.produit_id ORDER BY q DESC, l.produit_id LIMIT 5",
            [$aujourdhui->modify('-29 days')->getTimestamp()])->fetchAll(PDO::FETCH_KEY_PAIR);
        $meilleurs = [];
        foreach ($top as $id => $q) {
            $p = requete('SELECT nom, visuel, image FROM produits WHERE id = ?', [$id])->fetch();
            if ($p) {
                $meilleurs[] = ['id' => (string) $id, 'nom' => $p['nom'], 'visuel' => $p['visuel'], 'image' => urlImage($p['image']), 'quantite' => (int) $q];
            }
        }
        return ['semaine' => $semaine, 'statuts' => array_map('intval', $statuts) + ['confirmee' => 0, 'en_preparation' => 0, 'en_livraison' => 0],
            'meilleurs' => $meilleurs];
    }

    // ---------- Commandes ----------
    /** Filtres : statut (un statut, « actives » ou « terminees »), q, client, livreur, page. */
    public static function commandes(array $f): array
    {
        $ou = [];
        $v = [];
        $statut = self::filtre($f, 'statut');
        $actives = "('confirmee','en_preparation','en_livraison')";
        if ($statut === 'actives' || $statut === 'terminees') {
            $ou[] = 'c.statut ' . ($statut === 'actives' ? 'IN' : 'NOT IN') . " $actives";
        } elseif ($statut !== '') {
            $ou[] = 'c.statut = ?';
            $v[] = $statut;
        }
        foreach (['client' => 'c.client_id', 'livreur' => 'c.livreur_id'] as $cle => $colonne) {
            if (($x = self::filtre($f, $cle)) !== '') {
                $ou[] = "$colonne = ?";
                $v[] = $x;
            }
        }
        if (($q = self::filtre($f, 'q')) !== '') {
            $ou[] = "(c.reference LIKE ? ESCAPE '!' OR u.nom LIKE ? ESCAPE '!' OR u.telephone LIKE ? ESCAPE '!')";
            array_push($v, ...array_fill(0, 3, self::motif($q)));
        }
        // À traiter : la plus ancienne d'abord. Historique : la plus récente d'abord.
        $sens = $statut === 'actives' ? 'ASC' : 'DESC';
        $n = $statut === 'actives' ? 200 : self::PAGE;
        $l = requete('SELECT c.* FROM commandes c JOIN utilisateurs u ON u.id = c.client_id'
            . ($ou ? ' WHERE ' . implode(' AND ', $ou) : '')
            . " ORDER BY c.cree_le $sens, c.id LIMIT " . ($n + 1) . ' OFFSET ' . self::decalage($f, $n), $v)->fetchAll();
        return ['commandes' => array_map([Commandes::class, 'vueAdmin'], array_slice($l, 0, $n)), 'suite' => count($l) > $n];
    }

    public static function commande(string $ref): array
    {
        $c = requete('SELECT * FROM commandes WHERE reference = ?', [$ref])->fetch();
        if (!$c) {
            throw new ErreurApi(404, 'commande_introuvable', 'Commande introuvable.');
        }
        return Commandes::vueAdmin($c);
    }

    public static function statut(string $ref, array $c): array
    {
        Commandes::avancer($ref, texte($c, 'statut', 1, 20), null, texte($c, 'livreur_id', 0, 32) ?: null);
        return self::commande($ref);
    }

    public static function attribuer(string $ref, array $c): array
    {
        Commandes::attribuer($ref, texte($c, 'livreur_id', 1, 32));
        return self::commande($ref);
    }

    // ---------- Produits ----------
    public static function enregistrerProduit(?string $id, array $c): array
    {
        $nom = texte($c, 'nom', 1, 80);
        $marque = texte($c, 'marque', 1, 60);
        $description = texte($c, 'description', 0, 500);
        $visuel = texte($c, 'visuel', 0, 40);
        $categorie = texte($c, 'categorie', 1, 40);
        $remise = self::entier($c, 'remise', 0, 90);
        if (!preg_match('/^[a-z_]*$/', $visuel)) {
            throw new ErreurApi(422, 'champ_invalide', 'Illustration inconnue.', ['champ' => 'visuel']);
        }
        if (!requete('SELECT 1 FROM categories WHERE id = ?', [$categorie])->fetch()) {
            throw new ErreurApi(422, 'champ_invalide', 'Choisissez une catégorie.', ['champ' => 'categorie']);
        }
        $notes = [];
        foreach (self::liste($c, 'notes', 6) as $n) {
            $notes[] = texte(['note' => $n], 'note', 1, 40);
        }
        $formats = [];
        foreach (self::liste($c, 'formats', 12) as $f) {
            $f = is_array($f) ? $f : [];
            $formats[] = ['id' => texte($f, 'id', 0, 60), 'nom' => texte($f, 'nom', 1, 60), 'volume' => texte($f, 'volume', 1, 40),
                'unites' => self::entier($f, 'unites', 1, 999), 'prix' => self::entier($f, 'prix', 1, 10_000_000),
                'disponible' => self::oui($f, 'disponible')];
        }
        if (!$formats) {
            throw new ErreurApi(422, 'champ_invalide', 'Ajoutez au moins un format avec son prix.', ['champ' => 'formats']);
        }
        $contenu = [];
        foreach (self::liste($c, 'contenu', 12) as $a) {
            $a = is_array($a) ? $a : [];
            $contenu[texte($a, 'format_id', 1, 60)] = self::entier($a, 'quantite', 1, 99);
        }
        transaction(function () use (&$id, $nom, $marque, $description, $visuel, $categorie, $remise, $notes, $formats, $contenu, $c) {
            $v = [$categorie, $nom, $marque, $description, json_encode($notes, JSON_UNESCAPED_UNICODE), $visuel,
                self::oui($c, 'nouveau'), $remise, self::oui($c, 'disponible')];
            if ($id === null) {
                $id = 'p-' . bin2hex(random_bytes(5));
                $pos = (int) requete('SELECT COALESCE(MAX(position), -1) + 1 FROM produits')->fetchColumn();
                requete('INSERT INTO produits (categorie_id, nom, marque, description, notes, visuel, nouveau, remise, disponible, position, id)
                         VALUES (?,?,?,?,?,?,?,?,?,?,?)', [...$v, $pos, $id]);
            } else {
                self::produit($id);
                requete('UPDATE produits SET categorie_id=?, nom=?, marque=?, description=?, notes=?, visuel=?, nouveau=?, remise=?, disponible=?
                         WHERE id=?', [...$v, $id]);
            }
            $anciens = requete('SELECT id FROM formats WHERE produit_id = ?', [$id])->fetchAll(PDO::FETCH_COLUMN);
            $gardes = [];
            foreach ($formats as $i => $f) {
                $fv = [$f['nom'], $f['volume'], $f['unites'], $f['prix'], $f['disponible'], $i];
                if ($f['id'] === '') {
                    requete('INSERT INTO formats (nom, volume, unites, prix, disponible, position, id, produit_id) VALUES (?,?,?,?,?,?,?,?)',
                        [...$fv, 'f-' . bin2hex(random_bytes(5)), $id]);
                } elseif (in_array($f['id'], $anciens, true) && !in_array($f['id'], $gardes, true)) {
                    $gardes[] = $f['id'];
                    requete('UPDATE formats SET nom=?, volume=?, unites=?, prix=?, disponible=?, position=? WHERE id=?', [...$fv, $f['id']]);
                } else {
                    throw new ErreurApi(422, 'format_inconnu', "Un format n'existe plus. Rechargez le produit.");
                }
            }
            self::retirerFormats(array_diff($anciens, $gardes));
            self::ecrireContenu($id, $contenu);
        });
        return Catalogue::produitAdmin($id);
    }

    private static function retirerFormats(array $ids): void
    {
        foreach ($ids as $f) {
            $pack = requete('SELECT p.nom FROM pack_articles a JOIN produits p ON p.id = a.produit_id WHERE a.format_id = ?', [$f])->fetchColumn();
            if ($pack !== false) {
                throw new ErreurApi(409, 'format_utilise', "Ce format fait partie du pack « $pack ». Retirez-le d'abord du pack.");
            }
            requete('DELETE FROM formats WHERE id = ?', [$f]);
        }
    }

    private static function ecrireContenu(string $id, array $contenu): void
    {
        requete('DELETE FROM pack_articles WHERE produit_id = ?', [$id]);
        if ($contenu && requete('SELECT 1 FROM pack_articles a JOIN formats f ON f.id = a.format_id WHERE f.produit_id = ?', [$id])->fetch()) {
            throw new ErreurApi(409, 'pack_imbrique', 'Ce produit fait déjà partie d\'un pack : il ne peut pas devenir un pack.');
        }
        $i = 0;
        foreach ($contenu as $fid => $q) {
            $f = requete('SELECT f.volume, f.produit_id, p.nom FROM formats f JOIN produits p ON p.id = f.produit_id WHERE f.id = ?', [$fid])->fetch();
            if (!$f || $f['produit_id'] === $id || requete('SELECT 1 FROM pack_articles WHERE produit_id = ?', [$f['produit_id']])->fetch()) {
                throw new ErreurApi(422, 'pack_invalide', 'Un article du pack est invalide.');
            }
            $nom = $f['volume'] === '1 pièce' ? $f['nom'] : "{$f['nom']} {$f['volume']}";
            requete('INSERT INTO pack_articles (produit_id, format_id, nom, quantite, position) VALUES (?,?,?,?,?)', [$id, $fid, $nom, $q, $i++]);
        }
    }

    public static function disponibilite(string $id, array $c): array
    {
        self::produit($id);
        requete('UPDATE produits SET disponible = ? WHERE id = ?', [self::oui($c, 'disponible'), $id]);
        return Catalogue::produitAdmin($id);
    }

    public static function supprimerProduit(string $id): void
    {
        $p = self::produit($id);
        transaction(function () use ($id) {
            requete('DELETE FROM pack_articles WHERE produit_id = ?', [$id]);
            self::retirerFormats(requete('SELECT id FROM formats WHERE produit_id = ?', [$id])->fetchAll(PDO::FETCH_COLUMN));
            requete('DELETE FROM produits WHERE id = ?', [$id]);
            self::masquerBannieres('produit', $id);
        });
        self::effacerPhoto($p['image']);
    }

    private static function produit(string $id): array
    {
        $p = requete('SELECT * FROM produits WHERE id = ?', [$id])->fetch();
        if (!$p) {
            throw new ErreurApi(404, 'produit_introuvable', 'Produit introuvable.');
        }
        return $p;
    }

    // ---------- Photos ----------
    public static function photo(string $id, string $octets): array
    {
        $p = self::produit($id);
        requete('UPDATE produits SET image = ? WHERE id = ?', [self::ecrirePhoto($octets), $id]);
        self::effacerPhoto($p['image']);
        return Catalogue::produitAdmin($id);
    }

    /** Le type vient du contenu du fichier, jamais de ce qu'annonce l'expéditeur ; le nom est tiré au hasard. */
    private static function ecrirePhoto(string $octets): string
    {
        if ($octets === '' || strlen($octets) > 5 * 1024 * 1024) {
            throw new ErreurApi(422, 'photo_invalide', 'La photo doit peser 5 Mo au maximum.');
        }
        $t = @getimagesizefromstring($octets);
        $ext = [IMAGETYPE_JPEG => 'jpg', IMAGETYPE_PNG => 'png', IMAGETYPE_WEBP => 'webp'][$t[2] ?? 0] ?? null;
        if ($ext === null || $t[0] > 6000 || $t[1] > 6000) {
            throw new ErreurApi(422, 'photo_invalide', 'Photo illisible. Formats acceptés : JPEG, PNG ou WebP.');
        }
        $chemin = 'photos/' . bin2hex(random_bytes(16)) . ".$ext";
        if (file_put_contents(dossierPublic() . $chemin, $octets) !== strlen($octets)) {
            throw new RuntimeException("Écriture impossible : $chemin");
        }
        return $chemin;
    }

    public static function supprimerPhoto(string $id): array
    {
        $p = self::produit($id);
        requete('UPDATE produits SET image = NULL WHERE id = ?', [$id]);
        self::effacerPhoto($p['image']);
        return Catalogue::produitAdmin($id);
    }

    private static function effacerPhoto(?string $chemin): void
    {
        if ($chemin !== null && preg_match('#^photos/[a-f0-9]{32}\.(jpg|png|webp)$#', $chemin)) {
            @unlink(dossierPublic() . $chemin);
        }
    }

    // ---------- Carrousel de l'accueil ----------
    private const BANNIERES_MAX = 10;

    public static function enregistrerBanniere(?string $id, array $c): array
    {
        $type = texte($c, 'lien_type', 1, 12);
        $cible = '';
        if ($type === 'produit' || $type === 'categorie') {
            $cible = texte($c, 'lien_id', 1, 60);
            if (!requete('SELECT 1 FROM ' . ($type === 'produit' ? 'produits' : 'categories') . ' WHERE id = ?', [$cible])->fetch()) {
                throw new ErreurApi(422, 'champ_invalide', $type === 'produit' ? 'Choisissez un produit.' : 'Choisissez une catégorie.', ['champ' => 'lien_id']);
            }
        } elseif (!in_array($type, ['offres', 'catalogue', 'happy_hour'], true)) {
            throw new ErreurApi(422, 'champ_invalide', 'Choisissez ce que la bannière ouvre.', ['champ' => 'lien_type']);
        }
        $v = [texte($c, 'sur_titre', 0, 60), texte($c, 'titre', 1, 60), texte($c, 'badge', 0, 20), texte($c, 'bouton', 0, 24),
            $type, $cible, self::oui($c, 'actif')];
        if ($id !== null) {
            self::banniere($id);
            requete('UPDATE bannieres SET sur_titre=?, titre=?, badge=?, bouton=?, lien_type=?, lien_id=?, actif=? WHERE id=?', [...$v, $id]);
        } else {
            $n = requete('SELECT COUNT(*) n, COALESCE(MAX(position), -1) + 1 p FROM bannieres')->fetch();
            if ((int) $n['n'] >= self::BANNIERES_MAX) {
                throw new ErreurApi(409, 'carrousel_plein', 'Le carrousel est limité à ' . self::BANNIERES_MAX . ' bannières. Supprimez-en une d\'abord.');
            }
            $id = 'b-' . bin2hex(random_bytes(5));
            requete('INSERT INTO bannieres (sur_titre, titre, badge, bouton, lien_type, lien_id, actif, position, id) VALUES (?,?,?,?,?,?,?,?,?)',
                [...$v, (int) $n['p'], $id]);
        }
        return self::vueBanniere($id);
    }

    public static function photoBanniere(string $id, string $octets): array
    {
        $b = self::banniere($id);
        requete('UPDATE bannieres SET image = ? WHERE id = ?', [self::ecrirePhoto($octets), $id]);
        self::effacerPhoto($b['image']);
        return self::vueBanniere($id);
    }

    public static function supprimerBanniere(string $id): void
    {
        $b = self::banniere($id);
        requete('DELETE FROM bannieres WHERE id = ?', [$id]);
        self::effacerPhoto($b['image']);
    }

    /** Reçoit tous les identifiants, dans le nouvel ordre. */
    public static function ordonnerBannieres(array $c): array
    {
        $ids = self::liste($c, 'ids', 100);
        transaction(function () use ($ids) {
            $connus = requete('SELECT id FROM bannieres')->fetchAll(PDO::FETCH_COLUMN);
            if (count($ids) !== count($connus) || array_diff($connus, array_filter($ids, 'is_string'))) {
                throw new ErreurApi(409, 'carrousel_modifie', 'Le carrousel a changé entre-temps. Actualisez la liste.');
            }
            foreach ($ids as $i => $id) {
                requete('UPDATE bannieres SET position = ? WHERE id = ?', [$i, $id]);
            }
        });
        return Catalogue::bannieresAdmin();
    }

    /** Une bannière dont le produit ou la catégorie disparaît est masquée, prête à être réutilisée. */
    private static function masquerBannieres(string $type, string $cible): void
    {
        requete("UPDATE bannieres SET actif = 0, lien_type = 'catalogue', lien_id = '' WHERE lien_type = ? AND lien_id = ?", [$type, $cible]);
    }

    private static function banniere(string $id): array
    {
        $b = requete('SELECT * FROM bannieres WHERE id = ?', [$id])->fetch();
        if (!$b) {
            throw new ErreurApi(404, 'banniere_introuvable', 'Bannière introuvable.');
        }
        return $b;
    }

    private static function vueBanniere(string $id): array
    {
        return array_values(array_filter(Catalogue::bannieresAdmin(), fn ($b) => $b['id'] === $id))[0];
    }

    // ---------- Catégories ----------
    public static function enregistrerCategorie(?string $id, array $c): array
    {
        $nom = texte($c, 'nom', 1, 60);
        $icone = texte($c, 'icone', 1, 40);
        if (!preg_match('/^[a-z_]+$/', $icone)) {
            throw new ErreurApi(422, 'champ_invalide', 'Icône inconnue.', ['champ' => 'icone']);
        }
        if ($id === null) {
            $pos = (int) requete('SELECT COALESCE(MAX(position), -1) + 1 FROM categories')->fetchColumn();
            requete('INSERT INTO categories (id, nom, icone, position) VALUES (?,?,?,?)', ['c-' . bin2hex(random_bytes(5)), $nom, $icone, $pos]);
        } elseif (!requete('SELECT 1 FROM categories WHERE id = ?', [$id])->fetch()) {
            throw new ErreurApi(404, 'categorie_introuvable', 'Catégorie introuvable.');
        } else {
            requete('UPDATE categories SET nom = ?, icone = ? WHERE id = ?', [$nom, $icone, $id]);
        }
        return Catalogue::categories();
    }

    public static function supprimerCategorie(string $id): array
    {
        if (requete('SELECT 1 FROM produits WHERE categorie_id = ?', [$id])->fetch()) {
            throw new ErreurApi(409, 'categorie_utilisee', 'Cette catégorie contient des produits. Déplacez-les avant de la supprimer.');
        }
        transaction(function () use ($id) {
            requete('DELETE FROM categories WHERE id = ?', [$id]);
            self::masquerBannieres('categorie', $id);
            $r = Catalogue::reglages();
            $r['happy_hour']['categories'] = array_values(array_diff($r['happy_hour']['categories'], [$id]));
            Catalogue::ecrireReglage('happy_hour', $r['happy_hour']);
        });
        return Catalogue::categories();
    }

    // ---------- Réglages ----------
    public static function modifierReglages(array $c): array
    {
        $h = is_array($c['happy_hour'] ?? null) ? $c['happy_hour'] : [];
        $debut = self::entier($h, 'debut', 0, 23);
        $fin = self::entier($h, 'fin', 1, 24);
        if ($fin <= $debut) {
            throw new ErreurApi(422, 'champ_invalide', "L'heure de fin doit être après l'heure de début.", ['champ' => 'fin']);
        }
        $connues = array_column(Catalogue::categories(), 'id');
        $cats = array_values(array_unique(array_filter(self::liste($h, 'categories', 50), fn ($x) => in_array($x, $connues, true))));
        $actif = ($h['actif'] ?? false) === true;
        if ($actif && !$cats) {
            throw new ErreurApi(422, 'champ_invalide', 'Choisissez au moins une catégorie.', ['champ' => 'categories']);
        }
        $hh = ['actif' => $actif, 'debut' => $debut, 'fin' => $fin, 'remise' => self::entier($h, 'remise', 1, 90), 'categories' => $cats];
        $frais = self::entier($c, 'frais_livraison', 0, 1_000_000);
        transaction(function () use ($hh, $frais) {
            Catalogue::ecrireReglage('happy_hour', $hh);
            Catalogue::ecrireReglage('frais_livraison', $frais);
        });
        return Catalogue::reglages();
    }

    // ---------- Clients et livreurs ----------
    public static function clients(array $f): array
    {
        $q = self::filtre($f, 'q');
        $v = $q === '' ? [] : [self::motif($q), self::motif($q)];
        $l = requete("SELECT u.*, (SELECT COUNT(*) FROM commandes c WHERE c.client_id = u.id AND c.statut <> 'annulee') commandes,
                      (SELECT COALESCE(SUM(c.total), 0) FROM commandes c WHERE c.client_id = u.id AND c.statut = 'livree') depense
                      FROM utilisateurs u WHERE u.role = 'client'"
            . ($q === '' ? '' : " AND (u.nom LIKE ? ESCAPE '!' OR u.telephone LIKE ? ESCAPE '!')")
            . ' ORDER BY u.cree_le DESC, u.id LIMIT ' . (self::PAGE + 1) . ' OFFSET ' . self::decalage($f, self::PAGE), $v)->fetchAll();
        return ['clients' => array_map(fn ($u) => self::personne($u) + ['commandes' => (int) $u['commandes'], 'depense' => (int) $u['depense']],
            array_slice($l, 0, self::PAGE)), 'suite' => count($l) > self::PAGE];
    }

    public static function livreurs(): array
    {
        $l = requete("SELECT u.*, (SELECT COUNT(*) FROM commandes c WHERE c.livreur_id = u.id AND c.statut = 'en_livraison') en_cours,
                      (SELECT COUNT(*) FROM commandes c WHERE c.livreur_id = u.id AND c.statut = 'livree') livrees
                      FROM utilisateurs u WHERE u.role = 'livreur' ORDER BY u.actif DESC, u.nom, u.id")->fetchAll();
        return array_map(fn ($u) => self::personne($u) + ['en_cours' => (int) $u['en_cours'], 'livrees' => (int) $u['livrees']], $l);
    }

    private static function personne(array $u): array
    {
        return ['id' => $u['id'], 'nom' => $u['nom'], 'telephone' => $u['telephone'], 'email' => $u['email'],
            'actif' => (bool) $u['actif'], 'date' => (int) $u['cree_le']];
    }

    public static function enregistrerLivreur(?string $id, array $c): array
    {
        $nom = texte($c, 'nom', 2, 80);
        $tel = telephone($c);
        $mdp = $c['mot_de_passe'] ?? '';
        if ($id === null || $mdp !== '') {
            $mdp = Comptes::motDePasse($mdp, 8);
        }
        if ($id === null) {
            Comptes::creer('livreur', $nom, $tel, $mdp);
            return self::livreurs();
        }
        self::compte($id, ['livreur']);
        if (requete('SELECT 1 FROM utilisateurs WHERE telephone = ? AND id <> ?', [$tel, $id])->fetch()) {
            throw new ErreurApi(409, 'telephone_utilise', 'Un compte existe déjà avec ce numéro.');
        }
        requete('UPDATE utilisateurs SET nom = ?, telephone = ? WHERE id = ?', [$nom, $tel, $id]);
        if ($mdp !== '') {
            Comptes::changerMotDePasse($id, $mdp);
        }
        return self::livreurs();
    }

    /** Désactiver coupe aussitôt les sessions ouvertes. Les commandes passées sont conservées. */
    public static function activer(string $id, array $c): void
    {
        $u = self::compte($id, ['client', 'livreur']);
        $actif = self::oui($c, 'actif');
        if (!$actif && $u['role'] === 'livreur'
            && requete("SELECT 1 FROM commandes WHERE livreur_id = ? AND statut IN ('confirmee','en_preparation','en_livraison')", [$id])->fetch()) {
            throw new ErreurApi(409, 'livreur_occupe', 'Ce livreur a une commande en cours. Confiez-la d\'abord à un autre livreur.');
        }
        requete('UPDATE utilisateurs SET actif = ? WHERE id = ?', [$actif, $id]);
        if (!$actif) {
            requete('DELETE FROM sessions WHERE utilisateur_id = ?', [$id]);
        }
    }

    private static function compte(string $id, array $roles): array
    {
        $u = requete('SELECT * FROM utilisateurs WHERE id = ?', [$id])->fetch();
        if (!$u || !in_array($u['role'], $roles, true)) {
            throw new ErreurApi(404, 'compte_introuvable', 'Compte introuvable.');
        }
        return $u;
    }

    // ---------- Lecture des entrées ----------
    private static function filtre(array $f, string $cle): string
    {
        $v = $f[$cle] ?? '';
        return is_string($v) ? trim(mb_substr($v, 0, 80)) : '';
    }

    private static function motif(string $q): string
    {
        return '%' . strtr($q, ['!' => '!!', '%' => '!%', '_' => '!_']) . '%';
    }

    private static function decalage(array $f, int $n): int
    {
        return $n * (max(1, min(10_000, (int) self::filtre($f, 'page'))) - 1);
    }

    private static function entier(array $c, string $champ, int $min, int $max): int
    {
        $v = $c[$champ] ?? null;
        if (!is_int($v) || $v < $min || $v > $max) {
            throw new ErreurApi(422, 'champ_invalide', "Le champ « $champ » est invalide.", ['champ' => $champ]);
        }
        return $v;
    }

    private static function oui(array $c, string $champ): int
    {
        return ($c[$champ] ?? false) === true ? 1 : 0;
    }

    private static function liste(array $c, string $champ, int $max): array
    {
        $v = $c[$champ] ?? [];
        if (!is_array($v) || !array_is_list($v) || count($v) > $max) {
            throw new ErreurApi(422, 'champ_invalide', "Le champ « $champ » est invalide.", ['champ' => $champ]);
        }
        return $v;
    }
}
