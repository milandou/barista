<?php
declare(strict_types=1);

final class Catalogue
{
    /** Catalogue complet, au format attendu par l'application. Les photos y sont en chemin relatif. */
    public static function lire(): array
    {
        $r = self::reglages();
        // Happy Hour coupé : une plage vide, que les applications comprennent déjà.
        $h = $r['happy_hour']['actif'] ? $r['happy_hour'] : ['debut' => 0, 'fin' => 0, 'remise' => 0] + $r['happy_hour'];
        unset($h['actif']);
        return [
            'categories' => self::categories(),
            'happy_hour' => $h,
            'bannieres' => self::bannieres(true),
            'produits' => self::produits(),
            'livraison' => ['frais' => $r['frais_livraison']],
            'paiements' => self::paiements(),
        ];
    }

    /** Catalogue envoyé aux applications : photos en adresses complètes. */
    public static function publier(): array
    {
        $c = self::lire();
        $c['produits'] = array_map([self::class, 'avecPhoto'], $c['produits']);
        $c['bannieres'] = array_map([self::class, 'avecPhoto'], $c['bannieres']);
        return $c;
    }

    private static function avecPhoto(array $p): array
    {
        return ['image' => urlImage($p['image'])] + $p;
    }

    public static function produitAdmin(string $id): array
    {
        foreach (self::produits() as $p) {
            if ($p['id'] === $id) {
                return self::avecPhoto($p);
            }
        }
        throw new ErreurApi(404, 'produit_introuvable', 'Produit introuvable.');
    }

    /** Carrousel de l'accueil. Les clients ne reçoivent que les bannières visibles et illustrées. */
    public static function bannieres(bool $visibles): array
    {
        $l = requete('SELECT * FROM bannieres' . ($visibles ? ' WHERE actif = 1 AND image IS NOT NULL' : '') . ' ORDER BY position, id')->fetchAll();
        return array_map(fn ($b) => ['id' => $b['id'], 'image' => $b['image'], 'sur_titre' => $b['sur_titre'], 'titre' => $b['titre'],
            'badge' => $b['badge'], 'bouton' => $b['bouton'], 'lien_type' => $b['lien_type'], 'lien_id' => $b['lien_id']]
            + ($visibles ? [] : ['actif' => (bool) $b['actif']]), $l);
    }

    public static function bannieresAdmin(): array
    {
        return array_map([self::class, 'avecPhoto'], self::bannieres(false));
    }

    public static function categories(): array
    {
        return requete('SELECT id, nom, icone FROM categories ORDER BY position, id')->fetchAll();
    }

    public static function reglages(): array
    {
        $r = requete('SELECT cle, valeur FROM reglages')->fetchAll(PDO::FETCH_KEY_PAIR);
        $h = json_decode($r['happy_hour'], true, 8, JSON_THROW_ON_ERROR) + ['actif' => true];
        // Toutes ses catégories ont été supprimées : l'offre ne s'applique plus à rien.
        $h['actif'] = $h['actif'] && $h['categories'] !== [];
        return [
            'happy_hour' => $h,
            'frais_livraison' => (int) ($r['frais_livraison'] ?? config('FRAIS_LIVRAISON', '0')),
        ];
    }

    public static function ecrireReglage(string $cle, mixed $valeur): void
    {
        $existe = requete('SELECT 1 FROM reglages WHERE cle = ?', [$cle])->fetch();
        requete($existe ? 'UPDATE reglages SET valeur = ? WHERE cle = ?' : 'INSERT INTO reglages (valeur, cle) VALUES (?, ?)',
            [json_encode($valeur, JSON_THROW_ON_ERROR), $cle]);
    }

    private static function produits(): array
    {
        $formats = $articles = [];
        foreach (requete('SELECT * FROM formats ORDER BY position, id')->fetchAll() as $f) {
            $formats[$f['produit_id']][] = ['id' => $f['id'], 'nom' => $f['nom'], 'volume' => $f['volume'],
                'unites' => (int) $f['unites'], 'prix' => (int) $f['prix'], 'disponible' => (bool) $f['disponible']];
        }
        foreach (requete('SELECT * FROM pack_articles ORDER BY position')->fetchAll() as $a) {
            $articles[$a['produit_id']][] = ['format_id' => $a['format_id'], 'nom' => $a['nom'], 'quantite' => (int) $a['quantite']];
        }
        // « Les plus commandés » : quantités réellement commandées, hors annulations.
        $ventes = requete("SELECT l.produit_id, SUM(l.quantite) FROM commande_lignes l JOIN commandes c ON c.id = l.commande_id
                           WHERE c.statut <> 'annulee' GROUP BY l.produit_id")->fetchAll(PDO::FETCH_KEY_PAIR);
        $produits = [];
        foreach (requete('SELECT * FROM produits ORDER BY position, id')->fetchAll() as $p) {
            if (!isset($formats[$p['id']])) {
                continue; // sans format, rien à vendre
            }
            $produits[] = ['id' => $p['id'], 'nom' => $p['nom'], 'marque' => $p['marque'], 'categorie' => $p['categorie_id'],
                'visuel' => $p['visuel'], 'image' => $p['image'], 'description' => $p['description'],
                'notes' => json_decode($p['notes'], true) ?: [], 'commandes' => (int) ($ventes[$p['id']] ?? 0),
                'nouveau' => (bool) $p['nouveau'], 'remise' => (int) $p['remise'], 'disponible' => (bool) $p['disponible'],
                'formats' => $formats[$p['id']]] + (isset($articles[$p['id']]) ? ['contenu' => $articles[$p['id']]] : []);
        }
        return $produits;
    }

    /** Aucun encaissement en ligne n'est branché : tout se règle à la remise. */
    private static function paiements(): array
    {
        return [
            ['id' => 'especes', 'nom' => 'Espèces', 'description' => 'À régler au livreur, à la réception', 'icone' => 'billet'],
            ['id' => 'mobile_money', 'nom' => 'Mobile Money', 'description' => 'Transfert au livreur, à la réception', 'icone' => 'mobile'],
        ];
    }

    /** Premier remplissage depuis data/catalogue.json. Ne touche jamais à un catalogue existant. */
    public static function importer(): bool
    {
        // Le réglage reste même si la boutique vide son catalogue : l'exemple ne revient pas.
        if (requete("SELECT 1 FROM reglages WHERE cle = 'happy_hour'")->fetch()) {
            return false;
        }
        $d = self::depart();
        transaction(function () use ($d) {
            foreach ($d['categories'] as $i => $c) {
                requete('INSERT INTO categories (id, nom, icone, position) VALUES (?,?,?,?)', [$c['id'], $c['nom'], $c['icone'], $i]);
            }
            foreach ($d['produits'] as $i => $p) {
                requete('INSERT INTO produits (id, categorie_id, nom, marque, description, notes, visuel, image, nouveau, remise, disponible, position)
                         VALUES (?,?,?,?,?,?,?,?,?,?,?,?)',
                    [$p['id'], $p['categorie'], $p['nom'], $p['marque'], $p['description'], json_encode($p['notes'], JSON_UNESCAPED_UNICODE),
                     $p['visuel'], $p['image'], (int) $p['nouveau'], $p['remise'], (int) $p['disponible'], $i]);
                foreach ($p['formats'] as $j => $f) {
                    requete('INSERT INTO formats (id, produit_id, nom, volume, unites, prix, disponible, position) VALUES (?,?,?,?,?,?,?,?)',
                        [$f['id'], $p['id'], $f['nom'], $f['volume'], $f['unites'], $f['prix'], (int) $f['disponible'], $j]);
                }
            }
            foreach ($d['produits'] as $p) {
                foreach ($p['contenu'] ?? [] as $j => $a) {
                    requete('INSERT INTO pack_articles (produit_id, format_id, nom, quantite, position) VALUES (?,?,?,?,?)',
                        [$p['id'], $a['format_id'], $a['nom'], $a['quantite'], $j]);
                }
            }
            requete("INSERT INTO reglages (cle, valeur) VALUES ('happy_hour', ?)", [json_encode($d['happy_hour'])]);
        });
        return true;
    }

    /** Bannières de départ, à appeler une seule fois, à la création de la table. */
    public static function importerBannieres(): void
    {
        foreach (self::depart()['bannieres'] as $i => $b) {
            // Produit déjà retiré du catalogue : la bannière arrive masquée, prête à être réutilisée.
            $ok = $b['lien_type'] !== 'produit' || requete('SELECT 1 FROM produits WHERE id = ?', [$b['lien_id']])->fetch();
            requete('INSERT INTO bannieres (id, image, sur_titre, titre, badge, bouton, lien_type, lien_id, actif, position) VALUES (?,?,?,?,?,?,?,?,?,?)',
                [$b['id'], $b['image'], $b['sur_titre'], $b['titre'], $b['badge'], $b['bouton'],
                 $ok ? $b['lien_type'] : 'catalogue', $ok ? $b['lien_id'] : '', (int) (bool) $ok, $i]);
        }
    }

    private static function depart(): array
    {
        return json_decode((string) file_get_contents(__DIR__ . '/../data/catalogue.json'), true, 32, JSON_THROW_ON_ERROR);
    }
}
