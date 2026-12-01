-- ============================================
-- Migration V13: Système de Gestion des Immobilisations
-- ============================================
-- Description: Crée les tables pour la gestion des immobilisations (actifs fixes)
--              conforme OHADA et fiscalité camerounaise
-- Auteur: Système comptable PREDYKT
-- Date: 2025-01-05
-- ============================================

-- ============================================
-- TABLE: FIXED_ASSETS (Immobilisations)
-- ============================================

CREATE TABLE IF NOT EXISTS fixed_assets (
    id BIGSERIAL PRIMARY KEY,

    -- Entreprise concernée (MULTI-TENANT)
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,

    -- Identification de l'immobilisation
    asset_number VARCHAR(50) NOT NULL,              -- Numéro unique (ex: IMM-2024-001)
    asset_name VARCHAR(255) NOT NULL,               -- Nom (ex: Véhicule Renault Duster)
    description TEXT,                               -- Description détaillée

    -- Classification OHADA
    category VARCHAR(50) NOT NULL,                  -- INTANGIBLE, LAND, BUILDING, EQUIPMENT, VEHICLE, FURNITURE, IT_EQUIPMENT, FINANCIAL
    account_number VARCHAR(20) NOT NULL,            -- Compte OHADA (21x, 22x, 23x, 24x, 26x)

    -- Fournisseur et facture
    supplier_name VARCHAR(200),                     -- Nom du fournisseur
    invoice_number VARCHAR(100),                    -- Numéro de facture d'achat

    -- === ACQUISITION ===
    acquisition_date DATE NOT NULL,                 -- Date d'acquisition
    acquisition_cost NUMERIC(20, 2) NOT NULL CHECK (acquisition_cost >= 0), -- Coût d'acquisition HT
    acquisition_vat NUMERIC(20, 2) DEFAULT 0 CHECK (acquisition_vat >= 0),  -- TVA sur acquisition
    installation_cost NUMERIC(20, 2) DEFAULT 0 CHECK (installation_cost >= 0), -- Frais d'installation
    total_cost NUMERIC(20, 2),                      -- Coût total (calculé automatiquement)

    -- === AMORTISSEMENT ===
    depreciation_method VARCHAR(30) NOT NULL DEFAULT 'LINEAR', -- LINEAR, DECLINING_BALANCE, VARIABLE, EXCEPTIONAL
    useful_life_years INTEGER NOT NULL CHECK (useful_life_years > 0), -- Durée de vie en années
    depreciation_rate NUMERIC(10, 4),               -- Taux d'amortissement (%) - calculé auto
    residual_value NUMERIC(20, 2) DEFAULT 0 CHECK (residual_value >= 0), -- Valeur résiduelle
    depreciation_start_date DATE,                   -- Date de début d'amortissement

    -- === CESSION / SORTIE ===
    disposal_date DATE,                             -- Date de cession/mise au rebut
    disposal_amount NUMERIC(20, 2) CHECK (disposal_amount IS NULL OR disposal_amount >= 0), -- Prix de cession
    disposal_reason VARCHAR(500),                   -- Motif de sortie

    -- === LOCALISATION ===
    location VARCHAR(200),                          -- Lieu d'affectation (ex: Siège Yaoundé)
    department VARCHAR(100),                        -- Service utilisateur
    responsible_person VARCHAR(200),                -- Personne responsable

    -- === STATUTS ===
    is_active BOOLEAN NOT NULL DEFAULT TRUE,        -- Actif (non cédé)
    is_fully_depreciated BOOLEAN NOT NULL DEFAULT FALSE, -- Totalement amorti

    -- === INFORMATIONS COMPLÉMENTAIRES ===
    serial_number VARCHAR(100),                     -- Numéro de série
    registration_number VARCHAR(100),               -- Immatriculation (véhicules)
    notes TEXT,                                     -- Notes libres

    -- === AUDIT (hérité de BaseEntity) ===
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(255),
    updated_at TIMESTAMP,
    updated_by VARCHAR(255),
    version BIGINT DEFAULT 0,                       -- Optimistic locking

    -- === CONTRAINTES ===
    CONSTRAINT uk_fixed_asset_number UNIQUE (company_id, asset_number),
    CONSTRAINT chk_disposal_date CHECK (disposal_date IS NULL OR disposal_date >= acquisition_date),
    CONSTRAINT chk_depreciation_start CHECK (depreciation_start_date IS NULL OR depreciation_start_date >= acquisition_date)
);

-- ============================================
-- INDEX pour optimisation des requêtes
-- ============================================

-- Index composite pour filtrage par entreprise et statut actif
CREATE INDEX idx_fixed_assets_company ON fixed_assets(company_id);
CREATE INDEX idx_fixed_assets_active ON fixed_assets(company_id, is_active);

-- Index pour recherche par catégorie
CREATE INDEX idx_fixed_assets_category ON fixed_assets(company_id, category);

-- Index pour recherche par compte comptable
CREATE INDEX idx_fixed_assets_account ON fixed_assets(account_number);

-- Index pour tri chronologique
CREATE INDEX idx_fixed_assets_acquisition_date ON fixed_assets(acquisition_date);
CREATE INDEX idx_fixed_assets_disposal_date ON fixed_assets(disposal_date) WHERE disposal_date IS NOT NULL;

-- Index pour immobilisations amortissables
CREATE INDEX idx_fixed_assets_depreciable ON fixed_assets(company_id, is_active, is_fully_depreciated)
    WHERE is_active = TRUE AND is_fully_depreciated = FALSE;

-- ============================================
-- COMMENTAIRES sur les colonnes
-- ============================================

COMMENT ON TABLE fixed_assets IS 'Table des immobilisations (actifs fixes) conforme OHADA';

COMMENT ON COLUMN fixed_assets.category IS 'Catégorie OHADA: INTANGIBLE (21), LAND (22), BUILDING (23), EQUIPMENT (24), VEHICLE (245), FURNITURE (2441), IT_EQUIPMENT (2443), FINANCIAL (26)';
COMMENT ON COLUMN fixed_assets.depreciation_method IS 'Méthode d''amortissement: LINEAR (linéaire), DECLINING_BALANCE (dégressif), VARIABLE (usage), EXCEPTIONAL (exceptionnel)';
COMMENT ON COLUMN fixed_assets.useful_life_years IS 'Durée de vie utile conforme CGI Cameroun: Bâtiments 20 ans, Matériel 5 ans, Véhicules 4 ans, Mobilier 10 ans, Informatique 3 ans';
COMMENT ON COLUMN fixed_assets.depreciation_rate IS 'Taux d''amortissement annuel en %. Linéaire: 100/durée. Dégressif: (100/durée) × coefficient (1.5, 2.0 ou 2.5)';
COMMENT ON COLUMN fixed_assets.total_cost IS 'Coût total = acquisition_cost + installation_cost (base amortissable)';

-- ============================================
-- Données de référence (durées de vie fiscales Cameroun)
-- ============================================

-- Ces durées sont indicatives (CGI Cameroun, Annexe fiscale)
-- Elles seront utilisées comme valeurs par défaut dans l'application:
--
-- Immobilisations incorporelles (21): 5 ans
-- Terrains (22): Non amortissables
-- Bâtiments (23): 20 ans (usage professionnel)
-- Matériel et outillage (24): 5 ans
-- Matériel de transport (245): 4 ans
-- Mobilier de bureau (2441): 10 ans
-- Matériel informatique (2443): 3 ans
-- Immobilisations financières (26): Non amortissables

-- ============================================
-- Fin de la migration V13
-- ============================================
