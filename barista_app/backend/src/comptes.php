<?php
declare(strict_types=1);

final class Comptes
{
    private const DUREE_SESSION = 30 * 86400;
    private const DUREE_ADMIN = 7 * 86400;
    private const ESSAIS_MAX = 8;
    private const FENETRE = 900;

    public static function inscrire(array $c): array
    {
        $nom = texte($c, 'nom', 2, 80);
        $tel = telephone($c);
        $mdp = self::motDePasse($c['mot_de_passe'] ?? null, 6);
        $id = self::creer('client', $nom, $tel, $mdp);
        return self::ouvrir($id);
    }

    public static function motDePasse(mixed $mdp, int $min): string
    {
        // 72 octets : limite de bcrypt.
        if (!is_string($mdp) || mb_strlen($mdp) < $min || strlen($mdp) > 72) {
            throw new ErreurApi(422, 'mot_de_passe_invalide', "Le mot de passe doit contenir entre $min et 72 caractères.");
        }
        return $mdp;
    }

    /** Ferme aussi les sessions ouvertes, sauf celle qui fait la demande. */
    public static function changerMotDePasse(string $id, string $mdp, string $jetonGarde = ''): void
    {
        requete('UPDATE utilisateurs SET mot_de_passe = ? WHERE id = ?', [password_hash($mdp, PASSWORD_BCRYPT), $id]);
        requete('DELETE FROM sessions WHERE utilisateur_id = ? AND jeton_hash <> ?', [$id, hash('sha256', $jetonGarde)]);
    }

    /** Administrateur ou livreur : confirme son mot de passe actuel avant d'en changer. */
    public static function modifierMotDePasse(array $u, array $c, string $jeton): void
    {
        if (!password_verify(is_string($c['actuel'] ?? null) ? $c['actuel'] : '', $u['mot_de_passe'])) {
            throw new ErreurApi(422, 'mot_de_passe_incorrect', 'Le mot de passe actuel est incorrect.', ['champ' => 'actuel']);
        }
        self::changerMotDePasse($u['id'], self::motDePasse($c['nouveau'] ?? null, 8), $jeton);
    }

    public static function creer(string $role, string $nom, string $tel, string $mdp): string
    {
        if (requete('SELECT 1 FROM utilisateurs WHERE telephone = ?', [$tel])->fetch()) {
            throw new ErreurApi(409, 'telephone_utilise', 'Un compte existe déjà avec ce numéro.');
        }
        $id = identifiant();
        requete('INSERT INTO utilisateurs (id, role, nom, telephone, mot_de_passe, cree_le) VALUES (?,?,?,?,?,?)',
            [$id, $role, $nom, $tel, password_hash($mdp, PASSWORD_BCRYPT), time()]);
        return $id;
    }

    /** Chaque application a son entrée : un compte d'un autre rôle s'y comporte comme inconnu. */
    public static function connecter(array $c, string $ip, array $roles = ['client', 'livreur']): array
    {
        $tel = telephone($c);
        $mdp = is_string($c['mot_de_passe'] ?? null) ? $c['mot_de_passe'] : '';
        $cle = hash('sha256', "$tel|$ip");
        $t = requete('SELECT * FROM tentatives WHERE cle = ?', [$cle])->fetch();
        if ($t && $t['debut'] < time() - self::FENETRE) {
            requete('DELETE FROM tentatives WHERE cle = ?', [$cle]);
            $t = false;
        }
        if ($t && $t['nombre'] >= self::ESSAIS_MAX) {
            throw new ErreurApi(429, 'trop_de_tentatives', 'Trop de tentatives. Réessayez dans quelques minutes.');
        }
        $u = requete('SELECT * FROM utilisateurs WHERE telephone = ?', [$tel])->fetch();
        // Empreinte factice : même durée de réponse que le compte existe ou non.
        $empreinte = $u['mot_de_passe'] ?? '$2y$10$usesomesillystringfore7hnbRJHxXVLeakoG8K30oukPsA.ztMG';
        if (!password_verify($mdp, $empreinte) || !$u || !in_array($u['role'], $roles, true)) {
            $t ? requete('UPDATE tentatives SET nombre = nombre + 1 WHERE cle = ?', [$cle])
               : requete('INSERT INTO tentatives (cle, nombre, debut) VALUES (?,1,?)', [$cle, time()]);
            throw new ErreurApi(401, 'identifiants_invalides', 'Numéro ou mot de passe incorrect.');
        }
        requete('DELETE FROM tentatives WHERE cle = ?', [$cle]);
        if (!$u['actif']) {
            throw new ErreurApi(403, 'compte_desactive', 'Ce compte est désactivé. Adressez-vous à la boutique.');
        }
        return self::ouvrir($u['id']);
    }

    private static function ouvrir(string $id): array
    {
        $jeton = bin2hex(random_bytes(32));
        requete('DELETE FROM sessions WHERE expire_le < ?', [time()]);
        $u = requete('SELECT * FROM utilisateurs WHERE id = ?', [$id])->fetch();
        requete('INSERT INTO sessions (jeton_hash, utilisateur_id, expire_le) VALUES (?,?,?)',
            [hash('sha256', $jeton), $id, time() + ($u['role'] === 'admin' ? self::DUREE_ADMIN : self::DUREE_SESSION)]);
        return ['jeton' => $jeton, 'utilisateur' => self::vue($u)];
    }

    public static function fermer(string $jeton): void
    {
        requete('DELETE FROM sessions WHERE jeton_hash = ?', [hash('sha256', $jeton)]);
    }

    public static function exiger(string $jeton, string $role): array
    {
        $u = requete('SELECT u.* FROM sessions s JOIN utilisateurs u ON u.id = s.utilisateur_id
                      WHERE s.jeton_hash = ? AND s.expire_le > ? AND u.actif = 1', [hash('sha256', $jeton), time()])->fetch();
        if (!$u) {
            throw new ErreurApi(401, 'session_expiree', 'Votre session a expiré. Reconnectez-vous.');
        }
        if ($u['role'] !== $role) {
            throw new ErreurApi(403, 'acces_refuse', 'Accès refusé.');
        }
        return $u;
    }

    public static function modifier(array $u, array $c): array
    {
        $nom = texte($c, 'nom', 2, 80);
        $tel = telephone($c);
        $email = texte($c, 'email', 0, 120);
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            throw new ErreurApi(422, 'email_invalide', 'Adresse e-mail invalide.', ['champ' => 'email']);
        }
        if (requete('SELECT 1 FROM utilisateurs WHERE telephone = ? AND id <> ?', [$tel, $u['id']])->fetch()) {
            throw new ErreurApi(409, 'telephone_utilise', 'Un compte existe déjà avec ce numéro.');
        }
        requete('UPDATE utilisateurs SET nom = ?, telephone = ?, email = ? WHERE id = ?', [$nom, $tel, $email, $u['id']]);
        return self::vue(['nom' => $nom, 'telephone' => $tel, 'email' => $email]);
    }

    public static function vue(array $u): array
    {
        return ['nom' => $u['nom'], 'telephone' => $u['telephone'], 'email' => $u['email']];
    }

    // ---------- Adresses ----------
    public static function adresses(array $u): array
    {
        $l = requete('SELECT * FROM adresses WHERE utilisateur_id = ? ORDER BY cree_le, id', [$u['id']])->fetchAll();
        return array_map([self::class, 'vueAdresse'], $l);
    }

    public static function enregistrerAdresse(array $u, array $c, ?string $id): array
    {
        $type = $c['type'] ?? '';
        if (!in_array($type, ['domicile', 'bureau', 'autre'], true)) {
            throw new ErreurApi(422, 'champ_invalide', "Type d'adresse invalide.", ['champ' => 'type']);
        }
        $v = [$type, texte($c, 'libelle', 1, 60), texte($c, 'quartier', 2, 80), texte($c, 'detail', 3, 200), telephone($c)];
        if ($id === null) {
            $id = identifiant();
            requete('INSERT INTO adresses (type, libelle, quartier, detail, telephone, id, utilisateur_id, cree_le)
                     VALUES (?,?,?,?,?,?,?,?)', [...$v, $id, $u['id'], time()]);
        } else {
            self::adresse($u, $id);
            requete('UPDATE adresses SET type=?, libelle=?, quartier=?, detail=?, telephone=? WHERE id=? AND utilisateur_id=?',
                [...$v, $id, $u['id']]);
        }
        return self::vueAdresse(self::adresse($u, $id));
    }

    public static function adresse(array $u, string $id): array
    {
        $a = requete('SELECT * FROM adresses WHERE id = ? AND utilisateur_id = ?', [$id, $u['id']])->fetch();
        if (!$a) {
            throw new ErreurApi(404, 'adresse_introuvable', 'Adresse introuvable.');
        }
        return $a;
    }

    public static function supprimerAdresse(array $u, string $id): void
    {
        requete('DELETE FROM adresses WHERE id = ? AND utilisateur_id = ?', [$id, $u['id']]);
    }

    public static function vueAdresse(array $a): array
    {
        return array_intersect_key($a, array_flip(['id', 'type', 'libelle', 'quartier', 'detail', 'telephone']));
    }
}
