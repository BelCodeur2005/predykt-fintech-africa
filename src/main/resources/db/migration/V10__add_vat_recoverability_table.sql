-- ============================================
-- V10__add_vat_recoverability_table.sql
-- PREDYKT - Gestion de la TVA récupérable/non récupérable
-- Ajout: Table vat_transactions pour tracker la récupérabilité
-- ============================================

-- ============================================
-- TABLE: vat_transactions
-- Enregistre chaque transaction de TVA avec sa catégorie de récupérabilité
-- CRUCIAL pour la conformité fiscale camerounaise
-- ============================================
CREATE TABLE vat_transactions (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id),
    ledger_entry_id BIGINT REFERENCES general_ledger(id),
    supplier_id BIGINT REFERENCES suppliers(id),

    transaction_date DATE NOT NULL,
    vat_account_type VARCHAR(50) NOT NULL,  -- VAT_COLLECTED_SALES, VAT_RECOVERABLE_PURCHASES, etc.
    transaction_type VARCHAR(20) NOT NULL,  -- SALE, PURCHASE

    -- Montants
    amount_excluding_vat DECIMAL(15,2) NOT NULL,  -- Montant HT
    vat_rate DECIMAL(5,2) NOT NULL,               -- Taux TVA (19,25%)
    vat_amount DECIMAL(15,2) NOT NULL,            -- Montant total de TVA

    -- Récupérabilité
    recoverable_category VARCHAR(50) NOT NULL,    -- FULLY_RECOVERABLE, NON_RECOVERABLE_TOURISM_VEHICLE, etc.
    recoverable_percentage DECIMAL(5,2) NOT NULL DEFAULT 100.0,  -- 0%, 80%, 100%
    recoverable_vat_amount DECIMAL(15,2) DEFAULT 0,    -- Montant récupérable
    non_recoverable_vat_amount DECIMAL(15,2) DEFAULT 0, -- Montant NON récupérable

    -- Métadonnées
    description TEXT,
    non_recoverable_justification TEXT,
    invoice_reference VARCHAR(100),
    has_alert BOOLEAN DEFAULT FALSE,
    alert_message TEXT,

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0
);

-- Indexes de performance
CREATE INDEX idx_vat_tx_company ON vat_transactions(company_id);
CREATE INDEX idx_vat_tx_date ON vat_transactions(transaction_date);
CREATE INDEX idx_vat_tx_category ON vat_transactions(recoverable_category);
CREATE INDEX idx_vat_tx_ledger ON vat_transactions(ledger_entry_id);
CREATE INDEX idx_vat_tx_supplier ON vat_transactions(supplier_id);
CREATE INDEX idx_vat_tx_alert ON vat_transactions(has_alert);
CREATE INDEX idx_vat_tx_type ON vat_transactions(transaction_type);

-- Index composite pour les requêtes de déclaration TVA
CREATE INDEX idx_vat_tx_company_date_type ON vat_transactions(company_id, transaction_date, vat_account_type);

-- Commentaires
COMMENT ON TABLE vat_transactions IS 'Transactions de TVA avec gestion de la récupérabilité (conformité fiscale camerounaise)';
COMMENT ON COLUMN vat_transactions.recoverable_category IS 'Catégorie de récupérabilité: FULLY_RECOVERABLE, RECOVERABLE_80_PERCENT, NON_RECOVERABLE_*';
COMMENT ON COLUMN vat_transactions.recoverable_vat_amount IS 'Montant de TVA réellement déductible';
COMMENT ON COLUMN vat_transactions.non_recoverable_vat_amount IS 'Montant de TVA NON déductible (à ajouter au coût d''achat)';

-- Contraintes de cohérence
ALTER TABLE vat_transactions ADD CONSTRAINT chk_vat_tx_amounts_positive CHECK (
    amount_excluding_vat >= 0 AND
    vat_amount >= 0 AND
    recoverable_vat_amount >= 0 AND
    non_recoverable_vat_amount >= 0
);

ALTER TABLE vat_transactions ADD CONSTRAINT chk_vat_tx_rate CHECK (
    vat_rate >= 0 AND vat_rate <= 100
);

ALTER TABLE vat_transactions ADD CONSTRAINT chk_vat_tx_recoverable_pct CHECK (
    recoverable_percentage >= 0 AND recoverable_percentage <= 100
);

ALTER TABLE vat_transactions ADD CONSTRAINT chk_vat_tx_type CHECK (
    transaction_type IN ('SALE', 'PURCHASE')
);

-- Contrainte de cohérence: récupérable + non récupérable = total TVA
ALTER TABLE vat_transactions ADD CONSTRAINT chk_vat_tx_amounts_sum CHECK (
    ABS((recoverable_vat_amount + non_recoverable_vat_amount) - vat_amount) < 0.01
);

-- ============================================
-- VUE: Résumé TVA non récupérable par période
-- ============================================
CREATE OR REPLACE VIEW v_non_recoverable_vat_summary AS
SELECT
    vt.company_id,
    c.name as company_name,
    TO_CHAR(vt.transaction_date, 'YYYY-MM') as fiscal_month,
    vt.recoverable_category,
    COUNT(*) as transaction_count,
    SUM(vt.vat_amount) as total_vat,
    SUM(vt.recoverable_vat_amount) as total_recoverable,
    SUM(vt.non_recoverable_vat_amount) as total_non_recoverable,
    ROUND(
        (SUM(vt.recoverable_vat_amount) * 100.0) / NULLIF(SUM(vt.vat_amount), 0),
        2
    ) as recoverability_rate_pct
FROM vat_transactions vt
JOIN companies c ON vt.company_id = c.id
WHERE vt.transaction_type = 'PURCHASE'
GROUP BY vt.company_id, c.name, TO_CHAR(vt.transaction_date, 'YYYY-MM'), vt.recoverable_category
ORDER BY fiscal_month DESC, total_non_recoverable DESC;

COMMENT ON VIEW v_non_recoverable_vat_summary IS 'Résumé mensuel de la TVA non récupérable par catégorie';

-- ============================================
-- VUE: Alertes TVA récupérabilité
-- ============================================
CREATE OR REPLACE VIEW v_vat_recoverability_alerts AS
SELECT
    vt.id,
    vt.company_id,
    c.name as company_name,
    vt.transaction_date,
    vt.vat_account_type,
    vt.recoverable_category,
    vt.amount_excluding_vat,
    vt.vat_amount,
    vt.non_recoverable_vat_amount,
    vt.alert_message,
    vt.description,
    s.name as supplier_name,
    vt.invoice_reference,
    vt.created_at
FROM vat_transactions vt
JOIN companies c ON vt.company_id = c.id
LEFT JOIN suppliers s ON vt.supplier_id = s.id
WHERE vt.has_alert = TRUE
ORDER BY vt.transaction_date DESC, vt.non_recoverable_vat_amount DESC;

COMMENT ON VIEW v_vat_recoverability_alerts IS 'Transactions avec alertes de TVA non/partiellement récupérable';

-- ============================================
-- FONCTION: Calcul automatique des montants récupérables
-- ============================================
CREATE OR REPLACE FUNCTION calculate_vat_recoverability()
RETURNS TRIGGER AS $$
BEGIN
    -- Calculer le montant récupérable
    NEW.recoverable_vat_amount := (NEW.vat_amount * NEW.recoverable_percentage) / 100;

    -- Calculer le montant non récupérable
    NEW.non_recoverable_vat_amount := NEW.vat_amount - NEW.recoverable_vat_amount;

    -- Générer une alerte si TVA non récupérable
    IF NEW.non_recoverable_vat_amount > 0 THEN
        NEW.has_alert := TRUE;
        IF NEW.alert_message IS NULL THEN
            NEW.alert_message := '⚠️ TVA non récupérable: ' || NEW.non_recoverable_vat_amount || ' XAF';
        END IF;
    ELSE
        NEW.has_alert := FALSE;
        NEW.alert_message := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger sur INSERT et UPDATE
CREATE TRIGGER trg_vat_tx_calculate_recoverability
BEFORE INSERT OR UPDATE ON vat_transactions
FOR EACH ROW
EXECUTE FUNCTION calculate_vat_recoverability();

COMMENT ON FUNCTION calculate_vat_recoverability() IS 'Calcule automatiquement les montants de TVA récupérable/non récupérable';

-- ============================================
-- DONNÉES DE RÉFÉRENCE: Catégories de récupérabilité
-- ============================================
-- Table de référence pour la documentation (optionnel)
CREATE TABLE IF NOT EXISTS vat_recoverable_categories_ref (
    category VARCHAR(50) PRIMARY KEY,
    display_name VARCHAR(100) NOT NULL,
    recoverable_percentage DECIMAL(5,2) NOT NULL,
    description TEXT,
    legal_reference TEXT
);

INSERT INTO vat_recoverable_categories_ref (category, display_name, recoverable_percentage, description, legal_reference) VALUES
('FULLY_RECOVERABLE', 'Totalement récupérable', 100.0, 'TVA intégralement déductible (achats professionnels normaux)', 'CGI Art. 132'),
('RECOVERABLE_80_PERCENT', 'Récupérable à 80%', 80.0, 'TVA partiellement déductible (carburant VU selon réglementation)', 'CGI Art. 132'),
('NON_RECOVERABLE_TOURISM_VEHICLE', 'Non récupérable - Véhicule de tourisme', 0.0, 'TVA sur véhicules de tourisme (VP < 9 places)', 'CGI Art. 132 - Exclusion'),
('NON_RECOVERABLE_FUEL_VP', 'Non récupérable - Carburant VP', 0.0, 'TVA sur carburant pour véhicules de tourisme', 'CGI Art. 132 - Exclusion'),
('NON_RECOVERABLE_REPRESENTATION', 'Non récupérable - Représentation', 0.0, 'TVA sur frais de représentation (restaurants, hôtels non justifiés)', 'CGI Art. 132 - Exclusion'),
('NON_RECOVERABLE_LUXURY', 'Non récupérable - Dépenses de luxe', 0.0, 'TVA sur dépenses somptuaires et de luxe', 'CGI Art. 132 - Exclusion'),
('NON_RECOVERABLE_PERSONAL', 'Non récupérable - Services personnels', 0.0, 'TVA sur services à usage personnel (non professionnel)', 'CGI Art. 132 - Exclusion')
ON CONFLICT (category) DO NOTHING;

COMMENT ON TABLE vat_recoverable_categories_ref IS 'Table de référence des catégories de récupérabilité de la TVA (documentation)';

-- ============================================
-- GRANTS (si nécessaire)
-- ============================================
-- GRANT SELECT ON vat_transactions TO predykt_user;
-- GRANT SELECT ON v_non_recoverable_vat_summary TO predykt_user;
-- GRANT SELECT ON v_vat_recoverability_alerts TO predykt_user;
