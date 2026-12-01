-- ============================================================================
-- Migration V17: Ajout de notes comptables internes aux factures
-- ============================================================================
-- Description: Ajoute le champ internal_notes aux tables invoices et bills
--              pour permettre aux comptables d'ajouter des notes internes
--              NON visibles par les clients/fournisseurs
-- Author: PREDYKT Team
-- Date: 2025-01-07
-- ============================================================================

-- ============================================================================
-- 1. Ajouter internal_notes à la table invoices
-- ============================================================================

ALTER TABLE invoices
    ADD COLUMN IF NOT EXISTS internal_notes TEXT;

COMMENT ON COLUMN invoices.internal_notes IS 'Notes comptables internes (NON visibles par le client sur la facture)';

-- ============================================================================
-- 2. Ajouter internal_notes à la table bills
-- ============================================================================

ALTER TABLE bills
    ADD COLUMN IF NOT EXISTS internal_notes TEXT;

COMMENT ON COLUMN bills.internal_notes IS 'Notes comptables internes (NON visibles par le fournisseur)';

-- ============================================================================
-- 3. Ajouter des commentaires explicatifs sur les notes existantes
-- ============================================================================

COMMENT ON COLUMN invoices.notes IS 'Notes visibles par le client (apparaissent sur la facture imprimée)';
COMMENT ON COLUMN bills.notes IS 'Notes visibles (référence facture fournisseur, conditions, etc.)';

-- ============================================================================
-- FIN Migration V17
-- ============================================================================