-- ============================================
-- V5__add_tax_management_tables.sql
-- PREDYKT - Gestion fiscale camerounaise
-- Ajout: Fournisseurs, Configuration taxes, Calculs fiscaux
-- ============================================

-- ============================================
-- TABLE: suppliers (Fournisseurs avec NIU)
-- ============================================
CREATE TABLE suppliers (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id),
    name VARCHAR(200) NOT NULL,
    tax_id VARCHAR(50),
    niu_number VARCHAR(50),  -- Numéro d'Identifiant Unique (pour AIR)
    has_niu BOOLEAN NOT NULL DEFAULT FALSE,
    email VARCHAR(100),
    phone VARCHAR(20),
    address TEXT,
    city VARCHAR(100),
    country VARCHAR(2) DEFAULT 'CM',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    supplier_type VARCHAR(50),  -- GOODS, SERVICES, RENT, etc.
    payment_terms INTEGER DEFAULT 30,  -- Jours
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,
    CONSTRAINT uk_supplier_company_name UNIQUE(company_id, name)
);

CREATE INDEX idx_suppliers_company ON suppliers(company_id);
CREATE INDEX idx_suppliers_niu ON suppliers(niu_number);
CREATE INDEX idx_suppliers_active ON suppliers(is_active);

COMMENT ON TABLE suppliers IS 'Fournisseurs avec gestion du NIU pour calcul AIR (précompte)';
COMMENT ON COLUMN suppliers.niu_number IS 'Numéro d''Identifiant Unique - détermine le taux AIR (2,2% si présent, 5,5% si absent)';

-- ============================================
-- TABLE: tax_configurations
-- ============================================
CREATE TABLE tax_configurations (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id),
    tax_type VARCHAR(50) NOT NULL,  -- VAT, IS_ADVANCE, AIR_WITH_NIU, AIR_WITHOUT_NIU, IRPP_RENT, CNPS
    tax_name VARCHAR(100) NOT NULL,
    tax_rate DECIMAL(5,2) NOT NULL,  -- Pourcentage
    account_number VARCHAR(20) NOT NULL,  -- Compte OHADA de la taxe
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    is_automatic BOOLEAN DEFAULT TRUE,  -- Calcul automatique lors des imports
    apply_to_sales BOOLEAN DEFAULT FALSE,
    apply_to_purchases BOOLEAN DEFAULT FALSE,
    description TEXT,
    legal_reference VARCHAR(200),  -- Référence légale (ex: "Code Général des Impôts Art. 123")
    due_day INTEGER,  -- Jour du mois pour paiement (ex: 15 pour acompte IS)
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,
    CONSTRAINT uk_tax_config_company_type UNIQUE(company_id, tax_type)
);

CREATE INDEX idx_tax_config_company ON tax_configurations(company_id);
CREATE INDEX idx_tax_config_type ON tax_configurations(tax_type);
CREATE INDEX idx_tax_config_active ON tax_configurations(is_active);

COMMENT ON TABLE tax_configurations IS 'Configuration des taxes par entreprise (taux paramétrables)';

-- ============================================
-- TABLE: tax_calculations
-- ============================================
CREATE TABLE tax_calculations (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id),
    transaction_id BIGINT REFERENCES general_ledger(id),
    supplier_id BIGINT REFERENCES suppliers(id),
    tax_type VARCHAR(50) NOT NULL,
    calculation_date DATE NOT NULL,
    base_amount DECIMAL(15,2) NOT NULL,  -- Montant de base (HT)
    tax_rate DECIMAL(5,2) NOT NULL,
    tax_amount DECIMAL(15,2) NOT NULL,  -- Montant de la taxe calculée
    account_number VARCHAR(20) NOT NULL,
    status VARCHAR(20) DEFAULT 'CALCULATED',  -- CALCULATED, POSTED, PAID
    notes TEXT,
    has_alert BOOLEAN DEFAULT FALSE,  -- Alerte (ex: NIU manquant)
    alert_message TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    version BIGINT DEFAULT 0
);

CREATE INDEX idx_tax_calc_company ON tax_calculations(company_id);
CREATE INDEX idx_tax_calc_date ON tax_calculations(calculation_date);
CREATE INDEX idx_tax_calc_type ON tax_calculations(tax_type);
CREATE INDEX idx_tax_calc_status ON tax_calculations(status);
CREATE INDEX idx_tax_calc_alert ON tax_calculations(has_alert);

COMMENT ON TABLE tax_calculations IS 'Historique des calculs fiscaux automatiques';
COMMENT ON COLUMN tax_calculations.has_alert IS 'TRUE si alerte (ex: fournisseur sans NIU pour AIR)';

-- ============================================
-- TABLE: vat_declarations (Déclarations de TVA CA3/CA12)
-- ============================================
CREATE TABLE vat_declarations (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id),
    declaration_type VARCHAR(30) NOT NULL,  -- CA3_MONTHLY, CA12_ANNUAL
    fiscal_period VARCHAR(7) NOT NULL,  -- YYYY-MM
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    -- SECTION 1: TVA COLLECTÉE
    vat_collected_sales DECIMAL(15,2) DEFAULT 0,          -- Compte 4431
    vat_collected_services DECIMAL(15,2) DEFAULT 0,       -- Compte 4432
    vat_collected_works DECIMAL(15,2) DEFAULT 0,          -- Compte 4433
    total_vat_collected DECIMAL(15,2) DEFAULT 0,

    -- SECTION 2: TVA DÉDUCTIBLE
    vat_deductible_fixed_assets DECIMAL(15,2) DEFAULT 0,  -- Compte 4451
    vat_deductible_purchases DECIMAL(15,2) DEFAULT 0,     -- Compte 4452
    vat_deductible_transport DECIMAL(15,2) DEFAULT 0,     -- Compte 4453
    vat_deductible_services DECIMAL(15,2) DEFAULT 0,      -- Compte 4454
    total_vat_deductible DECIMAL(15,2) DEFAULT 0,

    -- SECTION 3: SOLDE
    previous_vat_credit DECIMAL(15,2) DEFAULT 0,          -- Crédit mois précédent
    vat_to_pay DECIMAL(15,2) DEFAULT 0,                   -- TVA à payer (Compte 4441)
    vat_credit_to_carry_forward DECIMAL(15,2) DEFAULT 0,  -- Crédit à reporter

    -- STATUT ET MÉTADONNÉES
    status VARCHAR(20) DEFAULT 'DRAFT',  -- DRAFT, VALIDATED, SUBMITTED, PAID
    submission_date DATE,
    payment_date DATE,
    reference_number VARCHAR(100),
    notes TEXT,

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT uk_vat_decl_company_period_type UNIQUE(company_id, fiscal_period, declaration_type)
);

CREATE INDEX idx_vat_decl_company ON vat_declarations(company_id);
CREATE INDEX idx_vat_decl_period ON vat_declarations(fiscal_period);
CREATE INDEX idx_vat_decl_status ON vat_declarations(status);

COMMENT ON TABLE vat_declarations IS 'Déclarations de TVA CA3 (mensuel) et CA12 (annuel)';
COMMENT ON COLUMN vat_declarations.vat_to_pay IS 'Montant de TVA à payer si positif, crédit de TVA si négatif';

-- Contraintes de cohérence
ALTER TABLE vat_declarations ADD CONSTRAINT chk_vat_decl_dates CHECK (end_date >= start_date);
ALTER TABLE vat_declarations ADD CONSTRAINT chk_vat_amounts_positive CHECK (
    vat_collected_sales >= 0 AND
    vat_collected_services >= 0 AND
    vat_collected_works >= 0 AND
    vat_deductible_fixed_assets >= 0 AND
    vat_deductible_purchases >= 0 AND
    vat_deductible_transport >= 0 AND
    vat_deductible_services >= 0
);

-- ============================================
-- INSERTION: Configurations fiscales par défaut (Cameroun)
-- ============================================
-- Note: Ces configurations seront créées automatiquement lors de la création d'une entreprise
-- Mais on peut aussi les insérer pour les entreprises existantes via un script

-- Exemple de configuration par défaut (à adapter selon l'entreprise)
-- INSERT INTO tax_configurations (company_id, tax_type, tax_name, tax_rate, account_number, apply_to_sales, apply_to_purchases, due_day, legal_reference)
-- SELECT
--     id as company_id,
--     'VAT' as tax_type,
--     'TVA - Taxe sur la Valeur Ajoutée' as tax_name,
--     19.25 as tax_rate,
--     '4431' as account_number,
--     TRUE as apply_to_sales,
--     FALSE as apply_to_purchases,
--     15 as due_day,
--     'CGI Art. 127' as legal_reference
-- FROM companies
-- WHERE is_vat_registered = TRUE
-- ON CONFLICT (company_id, tax_type) DO NOTHING;

-- ============================================
-- AJOUT: Sous-comptes OHADA spécifiques Cameroun
-- ============================================
-- Ces comptes seront ajoutés au chart-of-accounts-ohada.json
-- Et créés automatiquement lors de l'initialisation du plan comptable

-- Compte 4411: Acompte IS (IMF)
-- Compte 4478: AIR (Précompte) - déjà existe dans OHADA standard

-- ============================================
-- CONTRAINTES ADDITIONNELLES
-- ============================================

-- Vérifier que le taux de taxe est positif
ALTER TABLE tax_configurations ADD CONSTRAINT chk_tax_rate_positive CHECK (tax_rate >= 0 AND tax_rate <= 100);

-- Vérifier que le montant de taxe est positif
ALTER TABLE tax_calculations ADD CONSTRAINT chk_tax_amount_positive CHECK (tax_amount >= 0);

-- Vérifier que la date de fin > date de début pour déclarations
ALTER TABLE tax_declarations ADD CONSTRAINT chk_tax_decl_dates CHECK (end_date >= start_date);

-- ============================================
-- VUES UTILES
-- ============================================

-- Vue: Taxes mensuelles par type
CREATE OR REPLACE VIEW v_monthly_taxes AS
SELECT
    tc.company_id,
    c.name as company_name,
    tc.tax_type,
    tcfg.tax_name,
    TO_CHAR(tc.calculation_date, 'YYYY-MM') as fiscal_month,
    SUM(tc.tax_amount) as total_tax_amount,
    COUNT(*) as transaction_count,
    SUM(CASE WHEN tc.has_alert THEN 1 ELSE 0 END) as alert_count
FROM tax_calculations tc
JOIN companies c ON tc.company_id = c.id
LEFT JOIN tax_configurations tcfg ON tc.company_id = tcfg.company_id AND tc.tax_type = tcfg.tax_type
GROUP BY tc.company_id, c.name, tc.tax_type, tcfg.tax_name, TO_CHAR(tc.calculation_date, 'YYYY-MM');

COMMENT ON VIEW v_monthly_taxes IS 'Résumé mensuel des taxes par type';

-- Vue: Alertes fiscales actives
CREATE OR REPLACE VIEW v_tax_alerts AS
SELECT
    tc.id,
    tc.company_id,
    c.name as company_name,
    tc.tax_type,
    tc.calculation_date,
    tc.base_amount,
    tc.tax_amount,
    s.name as supplier_name,
    s.niu_number,
    tc.alert_message,
    tc.created_at
FROM tax_calculations tc
JOIN companies c ON tc.company_id = c.id
LEFT JOIN suppliers s ON tc.supplier_id = s.id
WHERE tc.has_alert = TRUE
ORDER BY tc.created_at DESC;

COMMENT ON VIEW v_tax_alerts IS 'Liste des alertes fiscales (ex: NIU manquant)';

-- ============================================
-- TRIGGERS
-- ============================================

-- Trigger: Vérifier que le NIU est renseigné si has_niu = TRUE
CREATE OR REPLACE FUNCTION check_niu_consistency()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.has_niu = TRUE AND (NEW.niu_number IS NULL OR NEW.niu_number = '') THEN
        RAISE EXCEPTION 'Le NIU doit être renseigné si has_niu est TRUE';
    END IF;

    IF NEW.niu_number IS NOT NULL AND NEW.niu_number != '' THEN
        NEW.has_niu := TRUE;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_supplier_niu_check
BEFORE INSERT OR UPDATE ON suppliers
FOR EACH ROW
EXECUTE FUNCTION check_niu_consistency();

COMMENT ON FUNCTION check_niu_consistency() IS 'Vérifie la cohérence entre has_niu et niu_number';
