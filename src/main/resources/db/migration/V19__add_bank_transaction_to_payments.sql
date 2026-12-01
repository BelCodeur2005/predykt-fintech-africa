-- Migration V19: Ajout de la relation Payment ↔ BankTransaction
-- Permet le rapprochement entre paiements logiques et transactions bancaires réelles
-- Auteur: PREDYKT System Optimizer
-- Date: 2025-01-10

-- ==============================================================================
-- 1. Ajout de la colonne bank_transaction_id dans la table payments
-- ==============================================================================

ALTER TABLE payments
    ADD COLUMN bank_transaction_id BIGINT;

-- ==============================================================================
-- 2. Ajout de la contrainte de clé étrangère
-- ==============================================================================

ALTER TABLE payments
    ADD CONSTRAINT fk_payment_bank_transaction
        FOREIGN KEY (bank_transaction_id)
            REFERENCES bank_transactions(id)
            ON DELETE SET NULL;

-- ==============================================================================
-- 3. Création d'index pour optimiser les requêtes de rapprochement
-- ==============================================================================

-- Index pour retrouver rapidement tous les paiements d'une transaction bancaire
CREATE INDEX idx_payments_bank_transaction ON payments(bank_transaction_id);

-- Index composé pour les requêtes de réconciliation (statut + bank_transaction)
CREATE INDEX idx_payments_bank_reconciliation
    ON payments(is_reconciled, bank_transaction_id);

-- ==============================================================================
-- 4. Commentaires pour documentation
-- ==============================================================================

COMMENT ON COLUMN payments.bank_transaction_id IS
'Transaction bancaire réelle associée après rapprochement. Permet de tracer le paiement logique vers le mouvement bancaire effectif. NULL si pas encore rapproché.';

-- ==============================================================================
-- 5. Vérifications de cohérence (optionnel - à exécuter en dev)
-- ==============================================================================

-- Vérifier qu'aucun paiement n'est marqué comme réconcilié sans bank_transaction_id
-- (Cette requête ne devrait retourner aucune ligne après migration)
-- SELECT id, payment_number, is_reconciled, bank_transaction_id
-- FROM payments
-- WHERE is_reconciled = true AND bank_transaction_id IS NULL;

-- ==============================================================================
-- NOTES:
-- - Un Payment peut avoir 0 ou 1 BankTransaction (relation N:1)
-- - Une BankTransaction peut avoir 0 ou plusieurs Payments (relation 1:N)
-- - Cas d'usage: virement groupé = 1 BankTransaction → plusieurs Payments
-- - Le rapprochement sera fait par PaymentReconciliationService
-- ==============================================================================
