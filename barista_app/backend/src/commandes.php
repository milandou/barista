<?php
declare(strict_types=1);

final class Commandes
{
    /** Transitions autorisées ; « livree » ne s'obtient que par validation du PIN. */
    private const SUITES = [
        'confirmee' => ['en_preparation', 'annulee'],
        'en_preparation' => ['en_livraison', 'annulee'],
        'en_livraison' => ['annulee'],
    ];
    private const PIN_ESSAIS = 5;
    private const PIN_BLOCAGE = 900;

    /** La meilleure remise s'applique (promotion produit ou happy hour), sans cumul. */
    public static function prix(array $produit, array $format, array $happy): int
    {
        $h = (int) (new DateTime('now', new DateTimeZone(config('FUSEAU', 'Africa/Brazzaville'))))->format('G');
        $actif = $h >= $happy['debut'] && $h < $happy['fin'] && in_array($produit['categorie'], $happy['categories'], true);
        $pct = max((int) $produit['remise'], $actif ? (int) $happy['remise'] : 0);
        return intdiv($format['prix'] * (100 - $pct) + 50, 100);
    }

    public static function creer(array $u, array $c): array
    {
        $cle = texte($c, 'cle_idempotence', 8, 64);
        $lire = fn () => requete('SELECT * FROM commandes WHERE client_id = ? AND cle_idempotence = ?', [$u['id'], $cle])->fetch();
        if ($deja = $lire()) {
            return self::vue($deja); // renvoi après coupure réseau : pas de doublon
        }
        $note = texte($c, 'note', 0, 200);
        $adresse = Comptes::vueAdresse(Comptes::adresse($u, (string) ($c['adresse_id'] ?? '')));
        $cat = Catalogue::lire();
        if (!in_array($c['paiement'] ?? '', array_column($cat['paiements'], 'id'), true)) {
            throw new ErreurApi(422, 'paiement_invalide', 'Moyen de paiement indisponible.');
        }
        $demandees = $c['lignes'] ?? null;
        if (!is_array($demandees) || !$demandees || count($demandees) > 50) {
            throw new ErreurApi(422, 'panier_invalide', 'Votre panier est vide ou invalide.');
        }
        $formats = [];
        foreach ($cat['produits'] as $p) {
            foreach ($p['formats'] as $f) {
                $formats[$f['id']] = [$p, $f];
            }
        }
        $lignes = [];
        $sous = 0;
        foreach ($demandees as $d) {
            $fid = is_array($d) ? (string) ($d['format_id'] ?? '') : '';
            $q = is_array($d) ? ($d['quantite'] ?? 0) : 0;
            if (!isset($formats[$fid]) || !is_int($q) || $q < 1 || $q > 99 || isset($lignes[$fid])) {
                throw new ErreurApi(422, 'panier_invalide', 'Un article du panier est invalide.');
            }
            [$p, $f] = $formats[$fid];
            if (!$p['disponible'] || !$f['disponible']) {
                throw new ErreurApi(409, 'article_indisponible', "{$p['nom']} ({$f['nom']}) n'est plus disponible.", ['format_id' => $fid]);
            }
            $prix = self::prix($p, $f, $cat['happy_hour']);
            $sous += $prix * $q;
            $lignes[$fid] = [$p['id'], $fid, json_encode([
                'nom' => $p['nom'], 'marque' => $p['marque'], 'format' => $f['nom'], 'volume' => $f['volume'],
                'visuel' => $p['visuel'], 'image' => $p['image'],
            ], JSON_UNESCAPED_UNICODE), $prix, $q];
        }
        $frais = $cat['livraison']['frais'];
        $total = $sous + $frais;
        if (($c['total_attendu'] ?? null) !== $total) {
            throw new ErreurApi(409, 'total_modifie', 'Les prix ont changé. Vérifiez le nouveau total avant de confirmer.', ['total' => $total]);
        }
        for ($essai = 0; ; $essai++) {
            try {
                transaction(function () use ($u, $cle, $adresse, $note, $c, $sous, $frais, $total, $lignes) {
                    $id = identifiant();
                    $ref = 'CMD-' . strtoupper(bin2hex(random_bytes(4)));
                    $pin = CodePin::generer();
                    requete('INSERT INTO commandes (id, reference, client_id, cle_idempotence, statut, adresse, note, paiement,
                             sous_total, frais_livraison, total, cree_le, pin_chiffre, pin_empreinte)
                             VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
                        [$id, $ref, $u['id'], $cle, 'confirmee', json_encode($adresse, JSON_UNESCAPED_UNICODE), $note, $c['paiement'],
                         $sous, $frais, $total, time(), CodePin::chiffrer($pin, $id), CodePin::empreinte($pin)]);
                    foreach (array_values($lignes) as $i => $l) {
                        requete('INSERT INTO commande_lignes (commande_id, position, produit_id, format_id, donnees, prix_unitaire, quantite)
                                 VALUES (?,?,?,?,?,?,?)', [$id, $i, ...$l]);
                    }
                    self::evenement($id, 'confirmee');
                });
                return self::vue($lire());
            } catch (PDOException $e) {
                // 23xxx : double envoi simultané ou collision de PIN / référence. 40001 : interblocage MySQL.
                if (!str_starts_with((string) $e->getCode(), '23') && (string) $e->getCode() !== '40001') {
                    throw $e;
                }
                if ($deja = $lire()) {
                    return self::vue($deja);
                }
                if ($essai >= 4) {
                    throw $e;
                }
            }
        }
    }

    public static function lister(array $u): array
    {
        $l = requete('SELECT * FROM commandes WHERE client_id = ? ORDER BY cree_le DESC, id LIMIT 100', [$u['id']])->fetchAll();
        return array_map([self::class, 'vue'], $l);
    }

    public static function lire(array $u, string $ref): array
    {
        $c = requete('SELECT * FROM commandes WHERE reference = ? AND client_id = ?', [$ref, $u['id']])->fetch();
        if (!$c) {
            throw new ErreurApi(404, 'commande_introuvable', 'Commande introuvable.');
        }
        return self::vue($c);
    }

    private static function evenement(string $id, string $statut): void
    {
        requete('INSERT INTO commande_evenements (commande_id, statut, date) VALUES (?,?,?)', [$id, $statut, time()]);
    }

    /** Vue destinée au client propriétaire : la seule qui contienne le PIN. */
    private static function vue(array $c): array
    {
        return self::detail($c) + ['pin' => $c['pin_chiffre'] !== null ? CodePin::dechiffrer($c['pin_chiffre'], $c['id']) : null];
    }

    /** Vue de l'administration : le client en plus, le PIN en moins. */
    public static function vueAdmin(array $c): array
    {
        $u = requete('SELECT id, nom, telephone FROM utilisateurs WHERE id = ?', [$c['client_id']])->fetch();
        return self::detail($c) + ['client' => $u, 'livreur_id' => $c['livreur_id'], 'pin_bloque' => $c['pin_bloque_jusqua'] > time()];
    }

    /**
     * Vue du livreur : jamais le PIN. Une fois la commande terminée, il ne garde ni le numéro
     * ni l'adresse précise du client.
     */
    public static function vueLivreur(array $c): array
    {
        $u = requete('SELECT nom, telephone FROM utilisateurs WHERE id = ?', [$c['client_id']])->fetch();
        $v = self::detail($c);
        unset($v['livreur']);
        if (!isset(self::SUITES[$c['statut']])) {
            $u['telephone'] = $v['adresse']['telephone'] = $v['adresse']['detail'] = '';
            $v['note'] = '';
        }
        return $v + ['client' => $u, 'pin_attente' => max(0, (int) $c['pin_bloque_jusqua'] - time())];
    }

    private static function detail(array $c): array
    {
        $lignes = array_map(function ($l) {
            $d = json_decode($l['donnees'], true);
            return ['produit_id' => $l['produit_id'], 'format_id' => $l['format_id'], 'prix_unitaire' => (int) $l['prix_unitaire'],
                'quantite' => (int) $l['quantite'], 'image' => urlImage($d['image'])] + $d;
        },
            requete('SELECT * FROM commande_lignes WHERE commande_id = ? ORDER BY position', [$c['id']])->fetchAll());
        $evts = array_map(fn ($e) => ['statut' => $e['statut'], 'date' => (int) $e['date']],
            requete('SELECT * FROM commande_evenements WHERE commande_id = ?', [$c['id']])->fetchAll());
        $ordre = ['confirmee', 'en_preparation', 'en_livraison', 'livree', 'annulee'];
        usort($evts, fn ($a, $b) => array_search($a['statut'], $ordre) <=> array_search($b['statut'], $ordre));
        $livreur = $c['livreur_id'] ? requete('SELECT nom, telephone FROM utilisateurs WHERE id = ?', [$c['livreur_id']])->fetch() : null;
        return [
            'reference' => $c['reference'], 'date' => (int) $c['cree_le'], 'statut' => $c['statut'], 'lignes' => $lignes,
            'sous_total' => (int) $c['sous_total'], 'frais_livraison' => (int) $c['frais_livraison'], 'total' => (int) $c['total'],
            'paiement' => $c['paiement'], 'adresse' => json_decode($c['adresse'], true), 'note' => $c['note'],
            'livreur' => $livreur ?: null, 'evenements' => $evts,
        ];
    }

    /** Confie une commande en cours à un livreur, ou à un autre. */
    public static function attribuer(string $ref, string $livreurId): void
    {
        $c = requete('SELECT statut FROM commandes WHERE reference = ?', [$ref])->fetch();
        if (!$c) {
            throw new ErreurApi(404, 'commande_introuvable', 'Commande introuvable.');
        }
        self::livreurActif('id', $livreurId);
        if (!isset(self::SUITES[$c['statut']])) {
            throw new ErreurApi(409, 'statut_invalide', 'Cette commande est terminée.');
        }
        requete('UPDATE commandes SET livreur_id = ? WHERE reference = ? AND statut = ?', [$livreurId, $ref, $c['statut']]);
    }

    private static function livreurActif(string $colonne, string $valeur): string
    {
        $l = requete("SELECT id FROM utilisateurs WHERE $colonne = ? AND role = 'livreur' AND actif = 1", [$valeur])->fetch();
        if (!$l) {
            throw new ErreurApi(404, 'livreur_introuvable', 'Livreur introuvable ou désactivé.');
        }
        return $l['id'];
    }

    /** Changement de statut par l'exploitant (application d'administration ou bin/statut.php), ou départ du livreur ($parLivreur). */
    public static function avancer(string $ref, string $statut, ?string $telLivreur = null, ?string $idLivreur = null, ?string $parLivreur = null): void
    {
        transaction(function () use ($ref, $statut, $telLivreur, $idLivreur, $parLivreur) {
            $c = requete('SELECT * FROM commandes WHERE reference = ?', [$ref])->fetch();
            if (!$c) {
                throw new ErreurApi(404, 'commande_introuvable', 'Commande introuvable.');
            }
            if ($parLivreur !== null && $c['livreur_id'] !== $parLivreur) {
                throw new ErreurApi(404, 'commande_introuvable', 'Cette commande ne vous est plus attribuée.');
            }
            if (!in_array($statut, self::SUITES[$c['statut']] ?? [], true)) {
                if ($parLivreur !== null) {
                    throw new ErreurApi(409, 'statut_invalide', $c['statut'] === 'confirmee' ? "La boutique n'a pas encore préparé cette commande." : 'Cette commande est terminée.');
                }
                throw new ErreurApi(409, 'transition_interdite', "Passage de « {$c['statut']} » à « $statut » interdit.");
            }
            $livreurId = $c['livreur_id'];
            if ($telLivreur !== null) {
                $livreurId = self::livreurActif('telephone', $telLivreur);
            } elseif ($idLivreur !== null) {
                $livreurId = self::livreurActif('id', $idLivreur);
            }
            if ($statut === 'en_livraison' && !$livreurId) {
                throw new ErreurApi(422, 'livreur_requis', 'Un livreur doit être attribué avant le départ.');
            }
            // Une commande annulée perd immédiatement son code.
            $pin = $statut === 'annulee' ? ', pin_chiffre = NULL, pin_empreinte = NULL' : '';
            $n = requete("UPDATE commandes SET statut = ?, livreur_id = ? $pin WHERE id = ? AND statut = ?",
                [$statut, $livreurId, $c['id'], $c['statut']])->rowCount();
            if ($n !== 1) {
                throw new ErreurApi(409, 'conflit', 'La commande vient de changer de statut.');
            }
            self::evenement($c['id'], $statut);
        });
    }

    /** Remise de la commande : appelée par l'application livreur. */
    public static function valider(array $livreur, string $ref, array $corps): array
    {
        $pin = $corps['pin'] ?? '';
        if (!is_string($pin) || !preg_match('/^\d{6}$/', $pin)) {
            throw new ErreurApi(422, 'pin_format', 'Le code doit contenir 6 chiffres.');
        }
        $c = requete('SELECT * FROM commandes WHERE reference = ? AND livreur_id = ?', [$ref, $livreur['id']])->fetch();
        if (!$c) {
            throw new ErreurApi(404, 'commande_introuvable', 'Commande introuvable ou non attribuée.');
        }
        if ($c['pin_utilise_le'] !== null) {
            throw new ErreurApi(409, 'pin_deja_utilise', 'Ce code a déjà été utilisé : la commande est livrée.');
        }
        if ($c['statut'] !== 'en_livraison') {
            throw new ErreurApi(409, 'statut_invalide', "Cette commande n'est pas en cours de livraison.");
        }
        $t = time();
        // Déblocage après le délai, puis réservation atomique d'un essai AVANT la comparaison :
        // des requêtes parallèles ne peuvent pas dépasser le quota.
        requete('UPDATE commandes SET pin_essais = 0, pin_bloque_jusqua = 0 WHERE id = ? AND pin_bloque_jusqua > 0 AND pin_bloque_jusqua <= ?', [$c['id'], $t]);
        // Le dernier essai pose le blocage dans la même écriture (MySQL évalue SET de gauche à droite).
        $reserve = requete('UPDATE commandes SET pin_bloque_jusqua = CASE WHEN pin_essais >= ? THEN ? ELSE 0 END,
                            pin_essais = pin_essais + 1 WHERE id = ? AND pin_essais < ?',
            [self::PIN_ESSAIS - 1, $t + self::PIN_BLOCAGE, $c['id'], self::PIN_ESSAIS])->rowCount();
        if ($reserve !== 1) {
            throw new ErreurApi(423, 'pin_bloque', 'Trop de codes erronés. Réessayez dans 15 minutes.');
        }
        $ok = transaction(function () use ($c, $pin, $t) {
            // Consommation atomique : un seul appel peut réussir, le code est détruit dans la même écriture.
            $n = requete("UPDATE commandes SET statut = 'livree', pin_utilise_le = ?, pin_chiffre = NULL, pin_empreinte = NULL
                          WHERE id = ? AND statut = 'en_livraison' AND pin_utilise_le IS NULL AND pin_empreinte = ?",
                [$t, $c['id'], CodePin::empreinte($pin)])->rowCount();
            if ($n === 1) {
                self::evenement($c['id'], 'livree');
            }
            return $n === 1;
        });
        if (!$ok) {
            $essais = (int) requete('SELECT pin_essais FROM commandes WHERE id = ?', [$c['id']])->fetchColumn();
            throw new ErreurApi(422, 'pin_incorrect', 'Code incorrect.', ['essais_restants' => max(0, self::PIN_ESSAIS - $essais)]);
        }
        return ['reference' => $ref, 'statut' => 'livree', 'livree_le' => $t];
    }
}
