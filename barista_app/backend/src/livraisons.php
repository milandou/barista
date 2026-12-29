<?php
declare(strict_types=1);

/** Ce que voit et fait un livreur : uniquement les commandes qui lui sont confiées, jamais le code PIN. */
final class Livraisons
{
    private const EN_COURS = "('confirmee','en_preparation','en_livraison')";
    private const PAGE = 20;

    /** À livrer, la plus ancienne d'abord. */
    public static function enCours(array $livreur): array
    {
        $l = requete('SELECT * FROM commandes WHERE livreur_id = ? AND statut IN ' . self::EN_COURS . ' ORDER BY cree_le, id LIMIT 200',
            [$livreur['id']])->fetchAll();
        return array_map([Commandes::class, 'vueLivreur'], $l);
    }

    public static function terminees(array $livreur, array $f): array
    {
        $page = max(1, min(10000, (int) (is_string($f['page'] ?? null) ? $f['page'] : 1)));
        $l = requete('SELECT * FROM commandes WHERE livreur_id = ? AND statut NOT IN ' . self::EN_COURS
            . ' ORDER BY COALESCE(pin_utilise_le, cree_le) DESC, id LIMIT ' . (self::PAGE + 1) . ' OFFSET ' . ($page - 1) * self::PAGE,
            [$livreur['id']])->fetchAll();
        return ['commandes' => array_map([Commandes::class, 'vueLivreur'], array_slice($l, 0, self::PAGE)), 'suite' => count($l) > self::PAGE];
    }

    public static function lire(array $livreur, string $ref): array
    {
        $c = requete('SELECT * FROM commandes WHERE reference = ? AND livreur_id = ?', [$ref, $livreur['id']])->fetch();
        if (!$c) {
            throw new ErreurApi(404, 'commande_introuvable', "Cette commande ne vous est plus attribuée.");
        }
        return Commandes::vueLivreur($c);
    }

    /** Le livreur a récupéré la commande : le client la voit partir. */
    public static function partir(array $livreur, string $ref): array
    {
        $c = self::lire($livreur, $ref);
        if ($c['statut'] !== 'en_livraison') { // déjà partie : la boutique l'a peut-être fait avant
            Commandes::avancer($ref, 'en_livraison', null, null, $livreur['id']);
        }
        return self::lire($livreur, $ref);
    }

    /** Remises du jour et argent à rapporter, par moyen de paiement. */
    public static function bilan(array $livreur): array
    {
        $jour = (new DateTimeImmutable('today', new DateTimeZone(config('FUSEAU', 'Africa/Brazzaville'))))->getTimestamp();
        $l = requete("SELECT paiement, COUNT(*) n, SUM(total) s FROM commandes
                      WHERE livreur_id = ? AND statut = 'livree' AND pin_utilise_le >= ? GROUP BY paiement", [$livreur['id'], $jour])->fetchAll();
        return [
            'livrees_jour' => array_sum(array_map('intval', array_column($l, 'n'))),
            'encaisse_jour' => (object) array_map('intval', array_column($l, 's', 'paiement')),
            'livrees_total' => (int) requete("SELECT COUNT(*) FROM commandes WHERE livreur_id = ? AND statut = 'livree'", [$livreur['id']])->fetchColumn(),
        ];
    }
}
