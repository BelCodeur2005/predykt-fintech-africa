-- =====================================================
-- Migration V8: Tables pour le rapprochement bancaire automatique
-- Crée les tables pour gérer les rapprochements bancaires OHADA
-- avec matching intelligent et support du matching multiple (N-1, 1-N)
-- =====================================================

-- =====================================================
-- Table: bank_reconciliations
-- Description: États de rapprochement bancaire conforme OHADA
-- Réconcilie le solde du relevé bancaire avec le solde comptable (compte 52X)
-- =====================================================
CREATE TABLE IF NOT EXISTS bank_reconciliations (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,

    -- Période et dates
    reconciliation_date DATE NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,

    -- Compte bancaire (OHADA: compte 52X)
    bank_account_number VARCHAR(50) NOT NULL,
    bank_name VARCHAR(200),
    gl_account_number VARCHAR(20),  -- Compte comptable (521, 522, etc.)
    statement_reference VARCHAR(100),

    -- === SECTION A: SOLDE SELON RELEVÉ BANCAIRE ===
    bank_statement_balance DECIMAL(15,2) NOT NULL,

    -- === SECTION B: AJUSTEMENTS AU SOLDE BANCAIRE ===
    cheques_issued_not_cashed DECIMAL(15,2) DEFAULT 0.00,
    deposits_in_transit DECIMAL(15,2) DEFAULT 0.00,
    bank_errors DECIMAL(15,2) DEFAULT 0.00,
    adjusted_bank_balance DECIMAL(15,2) DEFAULT 0.00,

    -- === SECTION C: SOLDE SELON LIVRE (COMPTABILITÉ) ===
    book_balance DECIMAL(15,2) NOT NULL,

    -- === SECTION D: AJUSTEMENTS AU SOLDE LIVRE ===
    credits_not_recorded DECIMAL(15,2) DEFAULT 0.00,
    debits_not_recorded DECIMAL(15,2) DEFAULT 0.00,
    bank_fees_not_recorded DECIMAL(15,2) DEFAULT 0.00,
    book_errors DECIMAL(15,2) DEFAULT 0.00,
    adjusted_book_balance DECIMAL(15,2) DEFAULT 0.00,

    -- === ÉCART ===
    difference DECIMAL(15,2) DEFAULT 0.00,
    is_balanced BOOLEAN DEFAULT FALSE,

    -- === WORKFLOW ET VALIDATION ===
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',  -- DRAFT, PENDING_REVIEW, REVIEWED, APPROVED, REJECTED, ARCHIVED
    prepared_by VARCHAR(100),
    prepared_at TIMESTAMP,
    reviewed_by VARCHAR(100),
    reviewed_at TIMESTAMP,
    approved_by VARCHAR(100),
    approved_at TIMESTAMP,
    rejection_reason TEXT,
    notes TEXT,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT fk_recon_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT uk_recon_company_account_date UNIQUE(company_id, bank_account_number, reconciliation_date)
);

CREATE INDEX idx_recon_company_date ON bank_reconciliations(company_id, reconciliation_date);
CREATE INDEX idx_recon_status ON bank_reconciliations(status);
CREATE INDEX idx_recon_account ON bank_reconciliations(bank_account_number);
CREATE INDEX idx_recon_balanced ON bank_reconciliations(is_balanced);

-- =====================================================
-- Table: bank_reconciliation_items
-- Description: Opérations en suspens d'un rapprochement bancaire
-- =====================================================
CREATE TABLE IF NOT EXISTS bank_reconciliation_items (
    id BIGSERIAL PRIMARY KEY,
    reconciliation_id BIGINT NOT NULL,

    -- Type d'opération en suspens
    item_type VARCHAR(50) NOT NULL,  -- CHEQUE_ISSUED_NOT_CASHED, DEPOSIT_IN_TRANSIT, etc.

    -- Détails de l'opération
    transaction_date DATE NOT NULL,
    amount DECIMAL(15,2) NOT NULL,
    description TEXT,
    reference VARCHAR(100),
    third_party VARCHAR(255),

    -- Liens vers les transactions sources
    bank_transaction_id BIGINT,
    gl_entry_id BIGINT,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT fk_item_reconciliation FOREIGN KEY (reconciliation_id) REFERENCES bank_reconciliations(id) ON DELETE CASCADE,
    CONSTRAINT fk_item_bank_transaction FOREIGN KEY (bank_transaction_id) REFERENCES bank_transactions(id) ON DELETE SET NULL,
    CONSTRAINT fk_item_gl_entry FOREIGN KEY (gl_entry_id) REFERENCES general_ledger(id) ON DELETE SET NULL
);

CREATE INDEX idx_item_reconciliation ON bank_reconciliation_items(reconciliation_id);
CREATE INDEX idx_item_type ON bank_reconciliation_items(item_type);
CREATE INDEX idx_item_date ON bank_reconciliation_items(transaction_date);

-- =====================================================
-- Table: bank_reconciliation_suggestions
-- Description: Suggestions de matching automatique persistées
-- Support du matching multiple (N-à-1, 1-à-N, N-à-M)
-- =====================================================
CREATE TABLE IF NOT EXISTS bank_reconciliation_suggestions (
    id BIGSERIAL PRIMARY KEY,
    reconciliation_id BIGINT NOT NULL,

    -- Type d'opération suggérée
    suggested_item_type VARCHAR(50) NOT NULL,

    -- Score de confiance
    confidence_score DECIMAL(5,2) NOT NULL,
    confidence_level VARCHAR(20),  -- EXCELLENT, GOOD, FAIR, LOW

    -- Statut de la suggestion
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',  -- PENDING, APPLIED, REJECTED, EXPIRED

    -- Détails de la suggestion
    suggested_amount DECIMAL(15,2) NOT NULL,
    description TEXT,
    third_party VARCHAR(255),
    transaction_date DATE,
    matching_reason TEXT,
    requires_manual_review BOOLEAN DEFAULT FALSE,

    -- Traçabilité des décisions
    rejection_reason TEXT,
    processed_by VARCHAR(100),

    -- Type de matching (support du matching multiple)
    match_type VARCHAR(20) DEFAULT 'SINGLE',  -- SINGLE, MANY_TO_ONE, ONE_TO_MANY, MANY_TO_MANY

    -- Métadonnées additionnelles (JSON)
    metadata TEXT,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT fk_suggestion_reconciliation FOREIGN KEY (reconciliation_id) REFERENCES bank_reconciliations(id) ON DELETE CASCADE
);

CREATE INDEX idx_suggestion_reconciliation ON bank_reconciliation_suggestions(reconciliation_id);
CREATE INDEX idx_suggestion_status ON bank_reconciliation_suggestions(status);
CREATE INDEX idx_suggestion_confidence ON bank_reconciliation_suggestions(confidence_score);
CREATE INDEX idx_suggestion_match_type ON bank_reconciliation_suggestions(match_type);

-- =====================================================
-- Table: suggestion_bank_transactions
-- Description: Table de liaison Many-to-Many entre suggestions et transactions bancaires
-- Permet le matching multiple (N transactions bancaires → 1 suggestion)
-- =====================================================
CREATE TABLE IF NOT EXISTS suggestion_bank_transactions (
    suggestion_id BIGINT NOT NULL,
    bank_transaction_id BIGINT NOT NULL,

    PRIMARY KEY (suggestion_id, bank_transaction_id),
    CONSTRAINT fk_sbt_suggestion FOREIGN KEY (suggestion_id) REFERENCES bank_reconciliation_suggestions(id) ON DELETE CASCADE,
    CONSTRAINT fk_sbt_bank_transaction FOREIGN KEY (bank_transaction_id) REFERENCES bank_transactions(id) ON DELETE CASCADE
);

CREATE INDEX idx_sbt_suggestion ON suggestion_bank_transactions(suggestion_id);
CREATE INDEX idx_sbt_bank_transaction ON suggestion_bank_transactions(bank_transaction_id);

-- =====================================================
-- Table: suggestion_gl_entries
-- Description: Table de liaison Many-to-Many entre suggestions et écritures comptables
-- Permet le matching multiple (N écritures GL → 1 suggestion)
-- =====================================================
CREATE TABLE IF NOT EXISTS suggestion_gl_entries (
    suggestion_id BIGINT NOT NULL,
    gl_entry_id BIGINT NOT NULL,

    PRIMARY KEY (suggestion_id, gl_entry_id),
    CONSTRAINT fk_sge_suggestion FOREIGN KEY (suggestion_id) REFERENCES bank_reconciliation_suggestions(id) ON DELETE CASCADE,
    CONSTRAINT fk_sge_gl_entry FOREIGN KEY (gl_entry_id) REFERENCES general_ledger(id) ON DELETE CASCADE
);

CREATE INDEX idx_sge_suggestion ON suggestion_gl_entries(suggestion_id);
CREATE INDEX idx_sge_gl_entry ON suggestion_gl_entries(gl_entry_id);

-- =====================================================
-- Triggers pour mise à jour automatique du updated_at
-- =====================================================
CREATE TRIGGER update_bank_reconciliations_updated_at
    BEFORE UPDATE ON bank_reconciliations
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_bank_reconciliation_items_updated_at
    BEFORE UPDATE ON bank_reconciliation_items
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_bank_reconciliation_suggestions_updated_at
    BEFORE UPDATE ON bank_reconciliation_suggestions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- Commentaires sur les tables
-- =====================================================
COMMENT ON TABLE bank_reconciliations IS 'États de rapprochement bancaire conforme OHADA - Réconcilie solde relevé bancaire et solde comptable';
COMMENT ON TABLE bank_reconciliation_items IS 'Opérations en suspens détaillées (chèques non encaissés, dépôts en transit, etc.)';
COMMENT ON TABLE bank_reconciliation_suggestions IS 'Suggestions de matching automatique générées par l''algorithme intelligent - Support du matching multiple';
COMMENT ON TABLE suggestion_bank_transactions IS 'Liaison Many-to-Many : Suggestions ↔ Transactions bancaires (matching N-1 ou N-M)';
COMMENT ON TABLE suggestion_gl_entries IS 'Liaison Many-to-Many : Suggestions ↔ Écritures comptables (matching 1-N ou N-M)';

-- =====================================================
-- Création d'un enum pour les types d'opérations en suspens
-- (Note: PostgreSQL supporte les ENUMs mais ici on utilise VARCHAR pour plus de flexibilité)
-- =====================================================
COMMENT ON COLUMN bank_reconciliation_items.item_type IS 'Types: CHEQUE_ISSUED_NOT_CASHED, DEPOSIT_IN_TRANSIT, BANK_ERROR, CREDIT_NOT_RECORDED, DEBIT_NOT_RECORDED, BANK_FEES_NOT_RECORDED, INTEREST_NOT_RECORDED, DIRECT_DEBIT_NOT_RECORDED, BANK_CHARGES_NOT_RECORDED, UNCATEGORIZED';
COMMENT ON COLUMN bank_reconciliations.status IS 'Workflow: DRAFT → PENDING_REVIEW → REVIEWED → APPROVED (ou REJECTED)';
COMMENT ON COLUMN bank_reconciliation_suggestions.status IS 'Cycle de vie: PENDING → APPLIED (acceptée) ou REJECTED (rejetée) ou EXPIRED (ignorée)';
COMMENT ON COLUMN bank_reconciliation_suggestions.match_type IS 'Types de matching: SINGLE (1-1), MANY_TO_ONE (N-1), ONE_TO_MANY (1-N), MANY_TO_MANY (N-M)';
