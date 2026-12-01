-- =====================================================
-- Migration V20: Table DEPOSITS (Acomptes/Avances)
-- =====================================================
-- Conformité OHADA: Compte 4191 "Clients - Avances et acomptes reçus sur commandes"
-- CGI Cameroun: TVA exigible dès réception de l'acompte (Article 128)
--
-- Cette migration crée la table des acomptes (deposits) qui permet de :
-- 1. Tracer les avances reçues des clients avant facturation finale
-- 2. Générer des reçus d'acompte distincts (RA-YYYY-NNNN)
-- 3. Calculer la TVA exigible sur encaissement
-- 4. Imputer les acomptes sur les factures finales
-- 5. Assurer la conformité OHADA et CGI Cameroun
--
-- @author PREDYKT System Optimizer
-- @since Phase 3 - Conformité OHADA Avancée
-- =====================================================

-- Table principale des acomptes
CREATE TABLE deposits (
    id BIGSERIAL PRIMARY KEY,

    -- Identification et traçabilité
    deposit_number VARCHAR(50) NOT NULL UNIQUE,              -- Ex: RA-2025-0001 (Reçu Acompte)
    deposit_date DATE NOT NULL,                              -- Date de réception de l'acompte

    -- Relations
    company_id BIGINT NOT NULL,                              -- Multi-tenant isolation
    customer_id BIGINT,                                      -- Client (peut être NULL si acompte avant création)
    invoice_id BIGINT,                                       -- Facture finale (NULL tant que non facturé)
    payment_id BIGINT,                                       -- Paiement correspondant

    -- Montants OHADA (avec TVA sur encaissement)
    amount_ht DECIMAL(15,2) NOT NULL,                       -- Montant HT de l'acompte
    vat_rate DECIMAL(5,2) NOT NULL DEFAULT 19.25,           -- Taux TVA (Cameroun: 19.25%)
    vat_amount DECIMAL(15,2) NOT NULL,                      -- TVA exigible sur acompte
    amount_ttc DECIMAL(15,2) NOT NULL,                      -- Montant TTC encaissé

    -- État de l'acompte
    is_applied BOOLEAN NOT NULL DEFAULT FALSE,               -- Acompte imputé sur facture finale ?
    applied_at TIMESTAMP,                                    -- Date d'imputation sur facture
    applied_by VARCHAR(100),                                 -- Utilisateur ayant fait l'imputation

    -- Documentation
    description TEXT,                                        -- Description de l'acompte
    customer_order_reference VARCHAR(100),                   -- Référence commande client
    deposit_receipt_url TEXT,                                -- URL du reçu d'acompte PDF généré
    notes TEXT,                                              -- Notes internes

    -- Audit trail
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    created_by VARCHAR(100),
    updated_by VARCHAR(100),

    -- Contraintes de cohérence métier
    CONSTRAINT chk_deposit_amounts CHECK (
        amount_ht > 0 AND
        vat_amount >= 0 AND
        amount_ttc > 0 AND
        amount_ttc = amount_ht + vat_amount
    ),
    CONSTRAINT chk_deposit_vat_rate CHECK (vat_rate >= 0 AND vat_rate <= 100),
    CONSTRAINT chk_deposit_applied_consistency CHECK (
        (is_applied = FALSE AND applied_at IS NULL AND applied_by IS NULL) OR
        (is_applied = TRUE AND applied_at IS NOT NULL)
    ),

    -- Clés étrangères
    CONSTRAINT fk_deposit_company FOREIGN KEY (company_id)
        REFERENCES companies(id) ON DELETE RESTRICT,
    CONSTRAINT fk_deposit_customer FOREIGN KEY (customer_id)
        REFERENCES customers(id) ON DELETE RESTRICT,
    CONSTRAINT fk_deposit_invoice FOREIGN KEY (invoice_id)
        REFERENCES invoices(id) ON DELETE RESTRICT,
    CONSTRAINT fk_deposit_payment FOREIGN KEY (payment_id)
        REFERENCES payments(id) ON DELETE RESTRICT
);

-- Index pour performance (multi-tenant obligatoire)
CREATE INDEX idx_deposits_company_id ON deposits(company_id);
CREATE INDEX idx_deposits_customer_id ON deposits(customer_id);
CREATE INDEX idx_deposits_invoice_id ON deposits(invoice_id);
CREATE INDEX idx_deposits_payment_id ON deposits(payment_id);
CREATE INDEX idx_deposits_deposit_date ON deposits(deposit_date);
CREATE INDEX idx_deposits_is_applied ON deposits(is_applied);
CREATE UNIQUE INDEX idx_deposits_deposit_number ON deposits(deposit_number);

-- Index composite pour requêtes fréquentes
CREATE INDEX idx_deposits_company_customer_date ON deposits(company_id, customer_id, deposit_date DESC);
CREATE INDEX idx_deposits_company_not_applied ON deposits(company_id, is_applied) WHERE is_applied = FALSE;

-- Trigger pour mise à jour automatique du timestamp
CREATE OR REPLACE FUNCTION update_deposits_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_deposits_updated_at
    BEFORE UPDATE ON deposits
    FOR EACH ROW
    EXECUTE FUNCTION update_deposits_updated_at();

-- Séquence pour génération des numéros de reçus d'acompte
CREATE SEQUENCE IF NOT EXISTS deposit_number_seq START 1;

-- =====================================================
-- Données de référence: Compte OHADA 4191
-- =====================================================
-- Insérer le compte 4191 dans le plan comptable si pas déjà présent
-- Ce compte est obligatoire selon SYSCOHADA pour les acomptes clients

-- Note: Cette insertion sera faite pour chaque société via ChartOfAccountsService
-- lors de l'initialisation du plan comptable OHADA standard

-- =====================================================
-- Commentaires sur les colonnes pour documentation PostgreSQL
-- =====================================================
COMMENT ON TABLE deposits IS 'Table des acomptes reçus des clients (OHADA Compte 4191). Permet la traçabilité complète des avances reçues avant facturation finale, avec TVA sur encaissement conforme CGI Cameroun.';
COMMENT ON COLUMN deposits.deposit_number IS 'Numéro unique du reçu d''acompte (format: RA-YYYY-NNNN)';
COMMENT ON COLUMN deposits.amount_ht IS 'Montant HT de l''acompte reçu (base de calcul TVA)';
COMMENT ON COLUMN deposits.vat_amount IS 'TVA exigible sur encaissement de l''acompte (19.25% au Cameroun)';
COMMENT ON COLUMN deposits.amount_ttc IS 'Montant TTC encaissé (amount_ht + vat_amount)';
COMMENT ON COLUMN deposits.is_applied IS 'Indique si l''acompte a été imputé sur une facture finale';
COMMENT ON COLUMN deposits.invoice_id IS 'Référence vers la facture finale sur laquelle l''acompte a été imputé (NULL si pas encore facturé)';
COMMENT ON COLUMN deposits.payment_id IS 'Référence vers le paiement correspondant à l''encaissement de l''acompte';
COMMENT ON COLUMN deposits.customer_order_reference IS 'Référence de la commande client justifiant l''acompte';
