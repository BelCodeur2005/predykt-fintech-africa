-- ============================================
-- Migration V11: Système de règles de détection de récupérabilité TVA
-- ============================================
-- Description: Crée la table recoverability_rules pour le moteur de règles optimisé
--              avec système de scoring, priorités, et machine learning
-- Auteur: Système de gestion TVA PREDYKT
-- Date: 2025-01-03
-- Version: EXHAUSTIVE avec mots-clés FR + EN
-- ============================================

-- Création de la table des règles de récupérabilité
CREATE TABLE IF NOT EXISTS recoverability_rules (
    id BIGSERIAL PRIMARY KEY,

    -- Identification
    name VARCHAR(200) NOT NULL,
    description TEXT,
    rule_type VARCHAR(50),  -- VEHICLE, FUEL, REPRESENTATION, LUXURY, PERSONAL, OTHER

    -- MULTI-TENANT: Portée de la règle
    scope_type VARCHAR(20) DEFAULT 'GLOBAL',  -- GLOBAL, COMPANY, CABINET, TENANT
    scope_id VARCHAR(100),                     -- company_id, cabinet_id, tenant_id selon scope_type (NULL si GLOBAL)
    company_id BIGINT REFERENCES companies(id) ON DELETE CASCADE,  -- Référence directe (pour règles COMPANY uniquement)

    -- Priorité et scoring
    priority INTEGER NOT NULL CHECK (priority >= 1 AND priority <= 100),
    confidence_score INTEGER DEFAULT 100 CHECK (confidence_score >= 0 AND confidence_score <= 100),

    -- Patterns de détection (regex)
    account_pattern VARCHAR(100),
    description_pattern VARCHAR(500),

    -- Mots-clés
    required_keywords VARCHAR(500),
    excluded_keywords VARCHAR(500),

    -- Résultat
    category VARCHAR(50) NOT NULL,
    reason TEXT,
    legal_reference VARCHAR(200),

    -- État
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    -- Métriques de performance (Machine Learning)
    match_count BIGINT DEFAULT 0,
    correction_count BIGINT DEFAULT 0,
    accuracy_rate NUMERIC(5, 2) DEFAULT 100.00,
    last_used_at TIMESTAMP,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_by VARCHAR(100)
);

-- Index pour performance
CREATE INDEX idx_recov_rule_priority ON recoverability_rules(priority);
CREATE INDEX idx_recov_rule_active ON recoverability_rules(is_active);
CREATE INDEX idx_recov_rule_category ON recoverability_rules(category);
CREATE INDEX idx_recov_rule_type ON recoverability_rules(rule_type);
CREATE INDEX idx_recov_rule_accuracy ON recoverability_rules(accuracy_rate);

-- Index MULTI-TENANT (CRITIQUE pour performance)
CREATE INDEX idx_recov_rule_scope ON recoverability_rules(scope_type, scope_id);
CREATE INDEX idx_recov_rule_company ON recoverability_rules(company_id);

-- ============================================
-- PRÉ-POPULATION DES RÈGLES PAR DÉFAUT
-- COUVERTURE EXHAUSTIVE FR + EN
-- ============================================

-- ============================================
-- CATÉGORIE 1: VÉHICULES DE TOURISME (0% récupérable)
-- ============================================

-- Règle 1: Véhicules de tourisme - Termes généraux
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VP - Termes généraux (FR+EN)',
    'Détecte les véhicules de tourisme via termes généraux français et anglais',
    'GLOBAL', NULL, NULL,  -- Règle GLOBAL partagée par tous
    10,
    95,
    '^2441',
    '(?i)\b(tourisme|voiture|vehicule de tourisme|vp|automobile|auto|car|passenger car|passenger vehicle|tourism vehicle|private car|company car)\b',
    NULL,
    'utilitaire,camion,vu,fourgon,commercial,utility,truck,van',
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Véhicule de tourisme - TVA non récupérable selon CGI Art. 132',
    'CGI Art. 132 - Exclusion véhicules de tourisme',
    'VEHICLE',
    TRUE
);

-- Règle 2: VP - Types de carrosserie
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VP - Types de carrosserie (FR+EN)',
    'Détecte les VP par type de carrosserie: berline, coupé, cabriolet, SUV, etc.',
    'GLOBAL', NULL, NULL,
    11,
    92,
    '^2441',
    '(?i)\b(berline|sedan|saloon|coupe|cabriolet|convertible|roadster|break|estate|wagon|citadine|hatchback|monospace|minivan|mpv|suv|4x4|crossover|compact|limousine)\b',
    NULL,
    'utilitaire,commercial,fourgon,camion,van,truck,pick-up,pickup',
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Véhicule de tourisme (type carrosserie) - TVA non récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 3: VP - Voiture de fonction / service
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VP - Voiture de fonction/service (FR+EN)',
    'Détecte les voitures de fonction, service, direction, pool',
    'GLOBAL', NULL, NULL,
    12,
    90,
    '^2441',
    '(?i)\b(fonction|service|pool|direction|directeur|dirigeant|gerant|patron|cadre|executive|manager|company car|service car|pool car|fleet car)\b',
    NULL,
    'utilitaire,commercial,fourgon,camion,van,truck',
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Voiture de fonction/service - TVA non récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 4: VP - Marques et modèles typiques tourisme
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VP - Modèles typiques tourisme',
    'Détecte les modèles de voitures particulières (Clio, Corolla, Golf, etc.)',
    'GLOBAL', NULL, NULL,
    13,
    85,
    '^2441',
    '(?i)\b(clio|megane|scenic|308|208|corolla|yaris|golf|polo|passat|focus|fiesta|astra|corsa|civic|accord|320|520|a3|a4|c-class|e-class)\b',
    NULL,
    'master|ducato|sprinter|transit|boxer|jumper|movano|crafter',
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Modèle véhicule tourisme - TVA non récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 5: VP - Mentions explicites usage privé
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VP - Usage privé explicite (FR+EN)',
    'Détecte les mentions d''usage privé, personnel, famille',
    'GLOBAL', NULL, NULL,
    14,
    95,
    '^2441',
    '(?i)\b(usage prive|usage personnel|perso|personnel|prive|private use|personal use|family car|personal car|non professionnel|non-professional)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Usage privé/personnel - TVA non récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- ============================================
-- CATÉGORIE 2: VÉHICULES UTILITAIRES (100% récupérable)
-- ============================================

-- Règle 6: VU - Termes généraux
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VU - Termes généraux (FR+EN)',
    'Détecte les véhicules utilitaires via termes généraux',
    'GLOBAL', NULL, NULL,
    20,
    95,
    '^2441',
    '(?i)\b(utilitaire|vu|vehicule utilitaire|commercial|utility vehicle|commercial vehicle|work vehicle|business vehicle|professional vehicle)\b',
    NULL,
    'tourisme,particulier,prive,personnel,private,personal,tourism',
    'FULLY_RECOVERABLE',
    'Véhicule utilitaire - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 7: VU - Types véhicules lourds et utilitaires
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VU - Véhicules lourds/utilitaires (FR+EN)',
    'Détecte camions, fourgons, fourgonnettes, pick-up, etc.',
    'GLOBAL', NULL, NULL,
    21,
    95,
    '^2441',
    '(?i)\b(camion|fourgon|fourgonnette|pick-up|pickup|benne|plateau|porteur|semi-remorque|poids-lourd|pl|truck|van|delivery van|cargo van|lorry|semi-truck|flatbed|tipper|dump truck)\b',
    NULL,
    'tourisme,berline,particulier,sedan,private',
    'FULLY_RECOVERABLE',
    'Véhicule utilitaire/poids lourd - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 8: VU - Engins et équipements professionnels
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VU - Engins professionnels (FR+EN)',
    'Détecte tracteur, chargeuse, grue, nacelle, BTP',
    'GLOBAL', NULL, NULL,
    22,
    95,
    '^2441',
    '(?i)\b(tracteur|chargeuse|pelleteuse|bulldozer|grue|nacelle|chariot elevateur|forklift|excavator|loader|crane|backhoe|grader|compacteur|compactor|btp|tp|construction|chantier|construction site)\b',
    NULL,
    NULL,
    'FULLY_RECOVERABLE',
    'Engin professionnel - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 9: VU - Marques et modèles utilitaires typiques
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VU - Modèles utilitaires typiques',
    'Détecte les modèles de VU (Master, Sprinter, Transit, etc.)',
    'GLOBAL', NULL, NULL,
    23,
    90,
    '^2441',
    '(?i)\b(master|trafic|kangoo|partner|berlingo|expert|jumpy|dispatch|ducato|daily|sprinter|vito|transit|connect|movano|vivaro|boxer|jumper|proace|crafter)\b',
    NULL,
    'clio|golf|corolla|308|civic|focus',
    'FULLY_RECOVERABLE',
    'Modèle véhicule utilitaire - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 10: VU - Mentions usage professionnel
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'VU - Usage professionnel explicite (FR+EN)',
    'Détecte usage professionnel, livraison, transport marchandises',
    'GLOBAL', NULL, NULL,
    24,
    92,
    '^2441',
    '(?i)\b(professionnel|professional|livraison|delivery|transport marchandise|cargo transport|freight|fret|chantier|work site|commercial use|business use|exploitation|operations)\b',
    NULL,
    'prive|personnel|tourisme|private|personal|tourism',
    'FULLY_RECOVERABLE',
    'Usage professionnel - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- ============================================
-- CATÉGORIE 3: CARBURANTS
-- ============================================

-- Règle 11: Carburant VP (0% récupérable)
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Carburant VP - Non récupérable (FR+EN)',
    'Carburant pour véhicules de tourisme - Couverture exhaustive',
    'GLOBAL', NULL, NULL,
    30,
    90,
    '^605',
    '(?i)\b(carburant|essence|gasoil|diesel|gas-oil|gazole|fuel|petrol|gasoline|super|sp95|sp98|sans-plomb|unleaded|premium|biocarburant|biofuel|ethanol|e10|e85|gpl|lpg|gnv|cng)\b.*(vp|voiture|tourisme|berline|citadine|sedan|particulier|private car|passenger|personal|prive)\b',
    NULL,
    'utilitaire,camion,vu,fourgon,commercial,truck,van,utility',
    'NON_RECOVERABLE_FUEL_VP',
    'Carburant véhicule tourisme - TVA non récupérable',
    'CGI Art. 132',
    'FUEL',
    TRUE
);

-- Règle 12: Carburant VU (80% récupérable)
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Carburant VU - 80% récupérable (FR+EN)',
    'Carburant pour véhicules utilitaires - Couverture exhaustive',
    'GLOBAL', NULL, NULL,
    31,
    90,
    '^605',
    '(?i)\b(carburant|essence|gasoil|diesel|gas-oil|gazole|fuel|petrol|gasoline|biocarburant|biofuel|gpl|lpg|gnv|cng|adblue)\b.*(vu|utilitaire|camion|fourgon|pick-up|pickup|poids-lourd|pl|commercial|truck|van|utility|delivery|cargo|professionnel|professional)\b',
    NULL,
    'tourisme,voiture,berline,vp,sedan,private,personal,particulier',
    'RECOVERABLE_80_PERCENT',
    'Carburant véhicule utilitaire - TVA 80% récupérable',
    'CGI Art. 132',
    'FUEL',
    TRUE
);

-- Règle 13: Carburant générique (défaut 80%)
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Carburant générique - Défaut 80% (FR+EN)',
    'Carburant sans précision - tous types',
    'GLOBAL', NULL, NULL,
    40,
    70,
    '^605',
    '(?i)\b(carburant|essence|gasoil|diesel|gas-oil|gazole|fuel|petrol|gasoline|super|sp95|sp98|sans-plomb|unleaded|premium|biocarburant|biofuel|ethanol|e10|e85|gpl|lpg|gnv|cng|adblue|station service|gas station|pompe|pump|plein|fill-up|ravitaillement|refueling)\b',
    NULL,
    NULL,
    'RECOVERABLE_80_PERCENT',
    'Carburant sans précision - Taux VU par défaut (80%)',
    'CGI Art. 132',
    'FUEL',
    TRUE
);

-- ============================================
-- CATÉGORIE 4: FRAIS DE REPRÉSENTATION (0% récupérable)
-- ============================================

-- Règle 14: Représentation - Restauration
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Représentation - Restauration (FR+EN)',
    'Restaurants, repas affaires, déjeuners clients - exhaustif',
    'GLOBAL', NULL, NULL,
    50,
    92,
    '^627',
    '(?i)\b(restaurant|resto|restauration|repas|dejeuner|diner|petit-dejeuner|dej affaire|repas affaire|lunch|dinner|breakfast|meal|business lunch|business dinner|business meal|client lunch|client dinner|traiteur|catering|banquet|buffet|cocktail|reception repas)\b',
    NULL,
    'cantine|cafeteria|personnel|employee',
    'NON_RECOVERABLE_REPRESENTATION',
    'Frais de représentation (restauration) - TVA non récupérable',
    'CGI Art. 132',
    'REPRESENTATION',
    TRUE
);

-- Règle 15: Représentation - Cadeaux et relations clients
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Représentation - Cadeaux clients (FR+EN)',
    'Cadeaux clients, objets publicitaires, goodies',
    'GLOBAL', NULL, NULL,
    51,
    90,
    '^627',
    '(?i)\b(cadeau|present|gift|cadeau client|client gift|cadeau affaire|business gift|objet publicitaire|promotional item|goodies|goodie bag|souvenir|panier garni|gift basket|corbeille|hamper|fleur|flower|bouquet|chocolat|chocolate|vin|wine|champagne)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_REPRESENTATION',
    'Frais de représentation (cadeaux) - TVA non récupérable',
    'CGI Art. 132',
    'REPRESENTATION',
    TRUE
);

-- Règle 16: Représentation - Réceptions et événements
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Représentation - Réceptions (FR+EN)',
    'Réceptions, cocktails, événements clients',
    'GLOBAL', NULL, NULL,
    52,
    90,
    '^627',
    '(?i)\b(reception|accueil|hospitalite|hospitality|cocktail|soiree|gala|evenement|event|vernissage|inauguration|opening|lancement|launch|seminar|seminaire|conference client|client event|networking|sponsor|sponsoring|parrainage|patronage)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_REPRESENTATION',
    'Frais de représentation (réceptions) - TVA non récupérable',
    'CGI Art. 132',
    'REPRESENTATION',
    TRUE
);

-- Règle 17: Représentation - Divertissement clients
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Représentation - Divertissement (FR+EN)',
    'Spectacles, sport, loisirs pour clients',
    'GLOBAL', NULL, NULL,
    53,
    88,
    '^627',
    '(?i)\b(spectacle|show|theatre|theater|cinema|concert|opera|ballet|musee|museum|galerie|gallery|match|sport|stade|stadium|loge|box seat|billet|ticket|place|seat|invitation|invite)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_REPRESENTATION',
    'Frais de représentation (divertissement) - TVA non récupérable',
    'CGI Art. 132',
    'REPRESENTATION',
    TRUE
);

-- ============================================
-- CATÉGORIE 5: DÉPENSES DE LUXE ET SOMPTUAIRES (0% récupérable)
-- ============================================

-- Règle 18: Luxe - Sports et loisirs de luxe
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Luxe - Sports et loisirs (FR+EN)',
    'Golf, équitation, yacht, chasse, pêche, ski, etc.',
    'GLOBAL', NULL, NULL,
    60,
    90,
    NULL,
    '(?i)\b(golf|country club|green fee|practice|driving range|equitation|horse riding|haras|ecurie|stable|yacht|yachting|bateau plaisance|pleasure boat|sailing|voilier|sailboat|chasse|hunting|safari|peche sportive|sport fishing|peche loisir|ski|station ski|ski resort|remontee mecanique|ski lift)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_LUXURY',
    'Dépense de luxe (sport/loisir) - TVA non récupérable',
    'CGI Art. 132',
    'LUXURY',
    TRUE
);

-- Règle 19: Luxe - Bien-être et spa
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Luxe - Bien-être et spa (FR+EN)',
    'Spa, thalasso, massage, institut beauté',
    'GLOBAL', NULL, NULL,
    61,
    88,
    NULL,
    '(?i)\b(spa|thalasso|thalassotherapie|thalassotherapy|hammam|sauna|jacuzzi|massage|soin|treatment|institut beaute|beauty salon|esthetique|aesthetic|manucure|manicure|pedicure|coiffeur|hairdresser|barbier|barber)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_LUXURY',
    'Dépense de luxe (bien-être) - TVA non récupérable',
    'CGI Art. 132',
    'LUXURY',
    TRUE
);

-- Règle 20: Luxe - Objets et services de luxe
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Luxe - Objets et services (FR+EN)',
    'Objets de luxe, art, joaillerie, collections',
    'GLOBAL', NULL, NULL,
    62,
    85,
    NULL,
    '(?i)\b(luxe|luxury|somptuaire|sumptuary|prestige|haut de gamme|high-end|premium|oeuvre art|artwork|tableau|painting|sculpture|antiquite|antique|bijou|jewelry|joaillerie|montre luxe|luxury watch|collection|collector|cave vin|wine cellar|grand cru|vintage)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_LUXURY',
    'Dépense de luxe (objets) - TVA non récupérable',
    'CGI Art. 132',
    'LUXURY',
    TRUE
);

-- ============================================
-- CATÉGORIE 6: DÉPENSES PERSONNELLES (0% récupérable)
-- ============================================

-- Règle 21: Personnel - Usage explicite
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Personnel - Usage personnel (FR+EN)',
    'Mentions explicites usage personnel, privé, individuel',
    'GLOBAL', NULL, NULL,
    70,
    95,
    NULL,
    '(?i)\b(personnel|prive|perso|individuel|personal|private|individual|non professionnel|non-professional|usage prive|private use|usage personnel|personal use)\b',
    NULL,
    'professionnel|professional|entreprise|company|business',
    'NON_RECOVERABLE_PERSONAL',
    'Dépense personnelle - TVA non récupérable',
    'CGI Art. 132',
    'PERSONAL',
    TRUE
);

-- Règle 22: Personnel - Dirigeants et actionnaires
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Personnel - Dirigeants (FR+EN)',
    'Dépenses dirigeants, gérants, actionnaires, associés',
    'GLOBAL', NULL, NULL,
    71,
    90,
    NULL,
    '(?i)\b(dirigeant|gerant|patron|pdg|dg|president|ceo|coo|cfo|directeur general|general manager|actionnaire|shareholder|associe|partner|proprietaire|owner|fondateur|founder)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_PERSONAL',
    'Dépense dirigeant/actionnaire - TVA non récupérable',
    'CGI Art. 132',
    'PERSONAL',
    TRUE
);

-- Règle 23: Personnel - Famille et proches
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Personnel - Famille (FR+EN)',
    'Dépenses famille, conjoint, enfants, proches',
    'GLOBAL', NULL, NULL,
    72,
    92,
    NULL,
    '(?i)\b(famille|familial|family|conjoint|epoux|epouse|spouse|mari|femme|husband|wife|enfant|child|children|fils|fille|son|daughter|parent|mere|pere|mother|father|frere|soeur|brother|sister)\b',
    NULL,
    NULL,
    'NON_RECOVERABLE_PERSONAL',
    'Dépense familiale - TVA non récupérable',
    'CGI Art. 132',
    'PERSONAL',
    TRUE
);

-- Règle 24: Personnel - Logement et résidence
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Personnel - Résidence personnelle (FR+EN)',
    'Logement personnel, résidence principale/secondaire',
    'GLOBAL', NULL, NULL,
    73,
    88,
    NULL,
    '(?i)\b(residence principale|main residence|residence secondaire|second home|vacation home|maison vacances|logement personnel|personal housing|domicile|domicile personnel|personal residence|appartement prive|private apartment)\b',
    NULL,
    'professionnel|bureau|office|commercial|business',
    'NON_RECOVERABLE_PERSONAL',
    'Logement personnel - TVA non récupérable',
    'CGI Art. 132',
    'PERSONAL',
    TRUE
);

-- ============================================
-- CATÉGORIE 7: LOCATION DE VÉHICULES
-- ============================================

-- Règle 25: Location VP (0% récupérable)
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Location VP - Non récupérable (FR+EN)',
    'Location véhicules de tourisme - tous types de contrats',
    'GLOBAL', NULL, NULL,
    80,
    90,
    '^622',
    '(?i)\b(location|leasing|loa|lld|credit-bail|renting|rental|hire|lease)\b.*(voiture|vehicule|tourisme|vp|berline|sedan|car|automobile|auto)\b',
    NULL,
    'utilitaire,camion,vu,fourgon,commercial,utility,truck,van',
    'NON_RECOVERABLE_TOURISM_VEHICLE',
    'Location véhicule tourisme - TVA non récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- Règle 26: Location VU (100% récupérable)
INSERT INTO recoverability_rules (
    name, description, scope_type, scope_id, company_id,
    priority, confidence_score,
    account_pattern, description_pattern, required_keywords, excluded_keywords,
    category, reason, legal_reference, rule_type, is_active
) VALUES (
    'Location VU - Récupérable (FR+EN)',
    'Location véhicules utilitaires - tous types',
    'GLOBAL', NULL, NULL,
    81,
    90,
    '^622',
    '(?i)\b(location|leasing|loa|lld|credit-bail|renting|rental|hire|lease)\b.*(utilitaire|vu|camion|fourgon|pick-up|pickup|poids-lourd|pl|commercial|utility|truck|van|cargo)\b',
    NULL,
    'tourisme,voiture,berline,vp,sedan,private,personal',
    'FULLY_RECOVERABLE',
    'Location véhicule utilitaire - TVA 100% récupérable',
    'CGI Art. 132',
    'VEHICLE',
    TRUE
);

-- ============================================
-- COMMENTAIRES FINAUX
-- ============================================

COMMENT ON TABLE recoverability_rules IS 'Règles de détection automatique de la récupérabilité de la TVA avec système de scoring et apprentissage - VERSION EXHAUSTIVE FR+EN - MULTI-TENANT';

COMMENT ON COLUMN recoverability_rules.scope_type IS 'Portée de la règle: GLOBAL (partagée), COMPANY (spécifique à une entreprise), CABINET (cabinet comptable), TENANT (ETI dédiée)';
COMMENT ON COLUMN recoverability_rules.scope_id IS 'ID de la portée (company_id, cabinet_id, tenant_id selon scope_type) - NULL pour GLOBAL';
COMMENT ON COLUMN recoverability_rules.company_id IS 'Référence directe à l''entreprise (pour règles COMPANY uniquement) - Facilite les requêtes JOIN';
COMMENT ON COLUMN recoverability_rules.priority IS 'Priorité de la règle (1 = plus haute). Les règles sont évaluées par priorité croissante';
COMMENT ON COLUMN recoverability_rules.confidence_score IS 'Score de confiance de la règle (0-100). Affecte le score final de matching';
COMMENT ON COLUMN recoverability_rules.account_pattern IS 'Pattern regex pour le numéro de compte OHADA (ex: ^2441 pour comptes 2441x)';
COMMENT ON COLUMN recoverability_rules.description_pattern IS 'Pattern regex pour la description (CASE INSENSITIVE)';
COMMENT ON COLUMN recoverability_rules.required_keywords IS 'Mots-clés obligatoires séparés par virgule (tous doivent être présents)';
COMMENT ON COLUMN recoverability_rules.excluded_keywords IS 'Mots-clés exclus séparés par virgule (si présents, règle ne s''applique pas)';
COMMENT ON COLUMN recoverability_rules.match_count IS 'Nombre de fois que cette règle a matché (statistiques ML)';
COMMENT ON COLUMN recoverability_rules.correction_count IS 'Nombre de corrections manuelles (indique si règle doit être revue)';
COMMENT ON COLUMN recoverability_rules.accuracy_rate IS 'Taux de précision = (matchCount - correctionCount) / matchCount × 100';
