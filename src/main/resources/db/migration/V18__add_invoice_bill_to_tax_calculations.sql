-- =====================================================
-- Migration V18: Ajout des relations Invoice/Bill dans tax_calculations
-- =====================================================
-- Date: 2025-12-10
-- Description: Ajout des colonnes invoice_id et bill_id pour traçabilité
--              des calculs fiscaux liés aux factures clients/fournisseurs
-- =====================================================

-- Ajouter la colonne invoice_id (facture client)
ALTER TABLE tax_calculations
ADD COLUMN invoice_id BIGINT;

-- Ajouter la colonne bill_id (facture fournisseur)
ALTER TABLE tax_calculations
ADD COLUMN bill_id BIGINT;

-- Ajouter les contraintes de clé étrangère
ALTER TABLE tax_calculations
ADD CONSTRAINT fk_tax_calc_invoice
    FOREIGN KEY (invoice_id)
    REFERENCES invoices(id)
    ON DELETE SET NULL;

ALTER TABLE tax_calculations
ADD CONSTRAINT fk_tax_calc_bill
    FOREIGN KEY (bill_id)
    REFERENCES bills(id)
    ON DELETE SET NULL;

-- Ajouter les index pour performance
CREATE INDEX idx_tax_calc_invoice ON tax_calculations(invoice_id);
CREATE INDEX idx_tax_calc_bill ON tax_calculations(bill_id);

-- Commentaires pour documentation
COMMENT ON COLUMN tax_calculations.invoice_id IS 'ID de la facture client associée (pour TVA collectée)';
COMMENT ON COLUMN tax_calculations.bill_id IS 'ID de la facture fournisseur associée (pour TVA déductible, AIR, IRPP)';
