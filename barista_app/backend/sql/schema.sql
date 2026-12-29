-- Schéma commun MySQL / MariaDB / SQLite. Dates en secondes UTC (epoch).
CREATE TABLE IF NOT EXISTS utilisateurs (
  id CHAR(32) PRIMARY KEY,
  role VARCHAR(10) NOT NULL DEFAULT 'client', -- client | livreur | admin
  nom VARCHAR(80) NOT NULL,
  telephone VARCHAR(20) NOT NULL UNIQUE,
  email VARCHAR(120) NOT NULL DEFAULT '',
  mot_de_passe VARCHAR(255) NOT NULL,
  cree_le BIGINT NOT NULL,
  actif TINYINT NOT NULL DEFAULT 1 -- 0 : connexion refusée
);
CREATE TABLE IF NOT EXISTS sessions (
  jeton_hash CHAR(64) PRIMARY KEY,
  utilisateur_id CHAR(32) NOT NULL,
  expire_le BIGINT NOT NULL,
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateurs(id)
);
CREATE TABLE IF NOT EXISTS tentatives (
  cle CHAR(64) PRIMARY KEY,
  nombre INT NOT NULL,
  debut BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS adresses (
  id CHAR(32) PRIMARY KEY,
  utilisateur_id CHAR(32) NOT NULL,
  type VARCHAR(10) NOT NULL,
  libelle VARCHAR(60) NOT NULL,
  quartier VARCHAR(80) NOT NULL,
  detail VARCHAR(200) NOT NULL,
  telephone VARCHAR(20) NOT NULL,
  cree_le BIGINT NOT NULL,
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateurs(id)
);
CREATE TABLE IF NOT EXISTS commandes (
  id CHAR(32) PRIMARY KEY,
  reference VARCHAR(20) NOT NULL UNIQUE,
  client_id CHAR(32) NOT NULL,
  cle_idempotence VARCHAR(64) NOT NULL,
  statut VARCHAR(20) NOT NULL,
  adresse TEXT NOT NULL,          -- copie figée (JSON)
  note VARCHAR(200) NOT NULL DEFAULT '',
  paiement VARCHAR(30) NOT NULL,
  sous_total INT NOT NULL,
  frais_livraison INT NOT NULL,
  total INT NOT NULL,
  livreur_id CHAR(32) NULL,
  cree_le BIGINT NOT NULL,
  -- Code PIN de remise : jamais stocké en clair.
  pin_chiffre VARCHAR(255) NULL,  -- AES-256-GCM, relu uniquement pour le client propriétaire
  pin_empreinte CHAR(64) NULL UNIQUE, -- HMAC-SHA256 ; NULL dès que le code est consommé
  pin_essais INT NOT NULL DEFAULT 0,
  pin_bloque_jusqua BIGINT NOT NULL DEFAULT 0,
  pin_utilise_le BIGINT NULL,
  UNIQUE (client_id, cle_idempotence),
  FOREIGN KEY (client_id) REFERENCES utilisateurs(id),
  FOREIGN KEY (livreur_id) REFERENCES utilisateurs(id)
);
CREATE TABLE IF NOT EXISTS commande_lignes (
  commande_id CHAR(32) NOT NULL,
  position INT NOT NULL,
  produit_id VARCHAR(60) NOT NULL,
  format_id VARCHAR(60) NOT NULL,
  donnees TEXT NOT NULL,          -- nom, marque, format, visuel figés (JSON)
  prix_unitaire INT NOT NULL,
  quantite INT NOT NULL,
  PRIMARY KEY (commande_id, position),
  FOREIGN KEY (commande_id) REFERENCES commandes(id)
);
CREATE TABLE IF NOT EXISTS commande_evenements (
  commande_id CHAR(32) NOT NULL,
  statut VARCHAR(20) NOT NULL,
  date BIGINT NOT NULL,
  PRIMARY KEY (commande_id, statut),
  FOREIGN KEY (commande_id) REFERENCES commandes(id)
);
-- ---------- Catalogue (géré ensuite par l'application d'administration) ----------
CREATE TABLE IF NOT EXISTS categories (
  id VARCHAR(40) PRIMARY KEY,
  nom VARCHAR(60) NOT NULL,
  icone VARCHAR(40) NOT NULL,
  position INT NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS produits (
  id VARCHAR(60) PRIMARY KEY,
  categorie_id VARCHAR(40) NOT NULL,
  nom VARCHAR(80) NOT NULL,
  marque VARCHAR(60) NOT NULL,
  description VARCHAR(500) NOT NULL DEFAULT '',
  notes TEXT NOT NULL,            -- liste JSON : ["Intense", "Court"]
  visuel VARCHAR(40) NOT NULL DEFAULT '', -- illustration dessinée par l'application
  image VARCHAR(255) NULL,        -- photo : ressource de l'application ou URL
  nouveau TINYINT NOT NULL DEFAULT 0,
  remise INT NOT NULL DEFAULT 0,  -- en %
  disponible TINYINT NOT NULL DEFAULT 1,
  position INT NOT NULL DEFAULT 0,
  FOREIGN KEY (categorie_id) REFERENCES categories(id)
);
CREATE TABLE IF NOT EXISTS formats (
  id VARCHAR(60) PRIMARY KEY,
  produit_id VARCHAR(60) NOT NULL,
  nom VARCHAR(60) NOT NULL,
  volume VARCHAR(40) NOT NULL,
  unites INT NOT NULL DEFAULT 1,
  prix INT NOT NULL,              -- FCFA, hors remise
  disponible TINYINT NOT NULL DEFAULT 1,
  position INT NOT NULL DEFAULT 0,
  FOREIGN KEY (produit_id) REFERENCES produits(id)
);
CREATE TABLE IF NOT EXISTS pack_articles (
  produit_id VARCHAR(60) NOT NULL,
  format_id VARCHAR(60) NOT NULL,
  nom VARCHAR(100) NOT NULL,
  quantite INT NOT NULL,
  position INT NOT NULL DEFAULT 0,
  PRIMARY KEY (produit_id, format_id),
  FOREIGN KEY (produit_id) REFERENCES produits(id),
  FOREIGN KEY (format_id) REFERENCES formats(id)
);
CREATE TABLE IF NOT EXISTS reglages (
  cle VARCHAR(40) PRIMARY KEY,
  valeur TEXT NOT NULL            -- JSON
);
-- Carrousel de l'accueil client. Un texte vide prend la valeur du moment (prix, Happy Hour).
CREATE TABLE IF NOT EXISTS bannieres (
  id VARCHAR(40) PRIMARY KEY,
  image VARCHAR(255) NULL,        -- ressource de l'application ou photo envoyée ; sans image, non affichée
  sur_titre VARCHAR(60) NOT NULL DEFAULT '',
  titre VARCHAR(60) NOT NULL,
  badge VARCHAR(20) NOT NULL DEFAULT '',
  bouton VARCHAR(24) NOT NULL DEFAULT '',
  lien_type VARCHAR(12) NOT NULL, -- produit | categorie | offres | catalogue | happy_hour
  lien_id VARCHAR(60) NOT NULL DEFAULT '', -- produit ou catégorie visé
  actif TINYINT NOT NULL DEFAULT 1,
  position INT NOT NULL DEFAULT 0
);
