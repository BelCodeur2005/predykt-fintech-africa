-- =====================================================================
-- Migration V21: Ajout de la table deposit_applications
-- Date: 11/12/2025
-- Description: Support de l'imputation partielle des acomptes sur plusieurs factures
-- Conformité: OHADA SYSCOHADA - Extension fonctionnelle
-- =====================================================================

-- Table deposit_applications
-- Cette table permet de tracker chaque imputation (partielle ou totale) d'un acompte sur une facture
-- Un acompte peut maintenant être fractionné sur plusieurs factures
CREATE TABLE deposit_applications (
    -- Identifiant technique
    id BIGSERIAL PRIMARY KEY,

    -- Relations
    deposit_id BIGINT NOT NULL,
    invoice_id BIGINT NOT NULL,
    company_id BIGINT NOT NULL,

    -- Montants de l'imputation (partielle ou totale)
    amount_ht DECIMAL(15,2) NOT NULL,
    vat_rate DECIMAL(5,2) NOT NULL DEFAULT 19.25,
    vat_amount DECIMAL(15,2) NOT NULL,
    amount_ttc DECIMAL(15,2) NOT NULL,

    -- Informations d'imputation
    applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    applied_by VARCHAR(255) NOT NULL,

    -- Journal entry reference (écriture comptable générée)
    journal_entry_id BIGINT,

    -- Notes et description
    notes TEXT,

    -- Audit trail
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(255),
    updated_by VARCHAR(255),

    -- Contraintes de clés étrangères
    CONSTRAINT fk_deposit_applications_deposit FOREIGN KEY (deposit_id)
        REFERENCES deposits(id) ON DELETE CASCADE,
    CONSTRAINT fk_deposit_applications_invoice FOREIGN KEY (invoice_id)
        REFERENCES invoices(id) ON DELETE CASCADE,
    CONSTRAINT fk_deposit_applications_company FOREIGN KEY (company_id)
        REFERENCES companies(id) ON DELETE CASCADE,

    -- Contraintes de validation métier
    CONSTRAINT chk_deposit_application_amounts CHECK (
        amount_ht > 0
        AND vat_amount >= 0
        AND amount_ttc > 0
        AND ABS(amount_ttc - (amount_ht + vat_amount)) < 0.01
    ),

    CONSTRAINT chk_deposit_application_vat_rate CHECK (
        vat_rate >= 0 AND vat_rate <= 100
    )
);

-- Index pour performance
CREATE INDEX idx_deposit_applications_deposit ON deposit_applications(deposit_id);
CREATE INDEX idx_deposit_applications_invoice ON deposit_applications(invoice_id);
CREATE INDEX idx_deposit_applications_company ON deposit_applications(company_id);
CREATE INDEX idx_deposit_applications_applied_at ON deposit_applications(applied_at);

-- Index composite pour recherches fréquentes
CREATE INDEX idx_deposit_applications_company_deposit ON deposit_applications(company_id, deposit_id);
CREATE INDEX idx_deposit_applications_company_invoice ON deposit_applications(company_id, invoice_id);
CREATE INDEX idx_deposit_applications_applied_date ON deposit_applications(company_id, applied_at DESC);

-- Trigger pour mise à jour automatique de updated_at
CREATE OR REPLACE FUNCTION update_deposit_applications_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_deposit_applications_updated_at
    BEFORE UPDATE ON deposit_applications
    FOR EACH ROW
    EXECUTE FUNCTION update_deposit_applications_updated_at();

-- =====================================================================
-- Modifications de la table deposits existante
-- =====================================================================

-- Ajout de colonnes pour support imputation partielle
ALTER TABLE deposits
    ADD COLUMN IF NOT EXISTS amount_applied DECIMAL(15,2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS amount_remaining DECIMAL(15,2) NOT NULL DEFAULT 0;

-- Contrainte: montant appliqué ne peut pas dépasser montant total
ALTER TABLE deposits
    ADD CONSTRAINT chk_deposit_amount_applied CHECK (
        amount_applied >= 0
        AND amount_applied <= amount_ttc
        AND amount_remaining >= 0
        AND ABS((amount_ttc - amount_applied) - amount_remaining) < 0.01
    );

-- Mettre à jour les colonnes pour les acomptes existants
UPDATE deposits
SET
    amount_applied = CASE WHEN is_applied THEN amount_ttc ELSE 0 END,
    amount_remaining = CASE WHEN is_applied THEN 0 ELSE amount_ttc END
WHERE amount_applied = 0 AND amount_remaining = 0;

-- =====================================================================
-- Vue matérialisée pour statistiques d'imputation
-- =====================================================================

-- Vue pour obtenir rapidement les statistiques d'imputation par acompte
CREATE MATERIALIZED VIEW mv_deposit_application_summary AS
SELECT
    d.id AS deposit_id,
    d.deposit_number,
    d.company_id,
    d.customer_id,
    d.amount_ttc AS total_amount,
    COALESCE(SUM(da.amount_ttc), 0) AS applied_amount,
    d.amount_ttc - COALESCE(SUM(da.amount_ttc), 0) AS remaining_amount,
    COUNT(da.id) AS application_count,
    COUNT(DISTINCT da.invoice_id) AS invoice_count,
    MIN(da.applied_at) AS first_application_date,
    MAX(da.applied_at) AS last_application_date,
    d.is_applied AS is_fully_applied
FROM deposits d
LEFT JOIN deposit_applications da ON d.id = da.deposit_id
GROUP BY d.id, d.deposit_number, d.company_id, d.customer_id, d.amount_ttc, d.is_applied;

-- Index sur la vue matérialisée
CREATE UNIQUE INDEX idx_mv_deposit_summary_deposit_id ON mv_deposit_application_summary(deposit_id);
CREATE INDEX idx_mv_deposit_summary_company ON mv_deposit_application_summary(company_id);
CREATE INDEX idx_mv_deposit_summary_customer ON mv_deposit_application_summary(customer_id);
CREATE INDEX idx_mv_deposit_summary_remaining ON mv_deposit_application_summary(company_id, remaining_amount)
    WHERE remaining_amount > 0;

-- Fonction pour rafraîchir la vue matérialisée (appelée automatiquement)
CREATE OR REPLACE FUNCTION refresh_deposit_application_summary()
RETURNS TRIGGER AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_deposit_application_summary;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour rafraîchir la vue après chaque imputation
CREATE TRIGGER trg_refresh_deposit_summary_after_application
    AFTER INSERT OR UPDATE OR DELETE ON deposit_applications
    FOR EACH STATEMENT
    EXECUTE FUNCTION refresh_deposit_application_summary();

-- =====================================================================
-- Commentaires pour documentation
-- =====================================================================

COMMENT ON TABLE deposit_applications IS
    'Table de suivi des imputations partielles ou totales des acomptes sur les factures. ' ||
    'Permet de fractionner un acompte sur plusieurs factures (Phase 2).';

COMMENT ON COLUMN deposit_applications.amount_ht IS
    'Montant HT de cette imputation partielle (peut être inférieur au montant total de l''acompte)';

COMMENT ON COLUMN deposit_applications.applied_by IS
    'Utilisateur ayant effectué l''imputation (nom ou ID)';

COMMENT ON COLUMN deposits.amount_applied IS
    'Montant total déjà imputé sur des factures (somme de toutes les applications)';

COMMENT ON COLUMN deposits.amount_remaining IS
    'Montant restant disponible pour imputation (amount_ttc - amount_applied)';

COMMENT ON MATERIALIZED VIEW mv_deposit_application_summary IS
    'Vue matérialisée contenant les statistiques d''imputation pour chaque acompte. ' ||
    'Rafraîchie automatiquement après chaque imputation.';

-- =====================================================================
-- Données de test (optionnel - à supprimer en production)
-- =====================================================================

-- Test: Acompte de 300 000 XAF imputé partiellement sur 2 factures
-- INSERT INTO deposit_applications (deposit_id, invoice_id, company_id, amount_ht, vat_rate, vat_amount, amount_ttc, applied_by, notes)
-- VALUES
--     (1, 10, 1, 100000, 19.25, 19250, 119250, 'SYSTEM', 'Première imputation partielle (40%)'),
--     (1, 11, 1, 150000, 19.25, 28875, 178875, 'SYSTEM', 'Deuxième imputation partielle (60%)');

-- =====================================================================
-- Fin de la migration V21
-- =====================================================================
