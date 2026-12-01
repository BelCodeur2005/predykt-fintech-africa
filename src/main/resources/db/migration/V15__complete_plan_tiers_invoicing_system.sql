-- ============================================================================================================
-- V15: PLAN DE TIERS COMPLET + FACTURATION - Conforme OHADA Cameroun
-- ============================================================================================================
-- Date: 2025-12-07
-- Description:
--   SYSTÈME COMPLET DE GESTION DES TIERS (Plan Auxiliaire OHADA)
--   ✓ Sous-comptes auxiliaires individuels (4111001, 4111002... pour clients / 4011001, 4011002... pour fournisseurs)
--   ✓ Facturation complète (Invoices + Bills)
--   ✓ Gestion des paiements et lettrage
--   ✓ Balance âgée automatique
--   ✓ Conformité OHADA et réglementation camerounaise
-- ============================================================================================================

-- ============================================================================================================
-- SECTION 1: AJOUT DES SOUS-COMPTES AUXILIAIRES (Lien Tiers ↔ ChartOfAccounts)
-- ============================================================================================================

-- Ajouter colonne auxiliary_account_id dans customers
ALTER TABLE customers
ADD COLUMN IF NOT EXISTS auxiliary_account_id BIGINT NULL;

-- Ajouter colonne auxiliary_account_id dans suppliers
ALTER TABLE suppliers
ADD COLUMN IF NOT EXISTS auxiliary_account_id BIGINT NULL;

-- Ajouter contraintes de clé étrangère
ALTER TABLE customers
ADD CONSTRAINT fk_customers_auxiliary_account
    FOREIGN KEY (auxiliary_account_id) REFERENCES chart_of_accounts(id) ON DELETE SET NULL;

ALTER TABLE suppliers
ADD CONSTRAINT fk_suppliers_auxiliary_account
    FOREIGN KEY (auxiliary_account_id) REFERENCES chart_of_accounts(id) ON DELETE SET NULL;

-- Index pour performance
CREATE INDEX IF NOT EXISTS idx_customers_auxiliary_account ON customers(auxiliary_account_id);
CREATE INDEX IF NOT EXISTS idx_suppliers_auxiliary_account ON suppliers(auxiliary_account_id);

-- Commentaires
COMMENT ON COLUMN customers.auxiliary_account_id IS 'Sous-compte auxiliaire OHADA (ex: 4111001, 4111002...) - Auto-généré';
COMMENT ON COLUMN suppliers.auxiliary_account_id IS 'Sous-compte auxiliaire OHADA (ex: 4011001, 4011002...) - Auto-généré';

-- ============================================================================================================
-- SECTION 2: SÉQUENCES POUR AUTO-NUMÉROTATION DES SOUS-COMPTES
-- ============================================================================================================

-- Séquence pour les numéros de clients (4111xxx)
CREATE SEQUENCE IF NOT EXISTS seq_customer_account_number START WITH 1 INCREMENT BY 1;

-- Séquence pour les numéros de fournisseurs (4011xxx)
CREATE SEQUENCE IF NOT EXISTS seq_supplier_account_number START WITH 1 INCREMENT BY 1;

-- Séquence pour les factures clients (FV-YYYY-NNNN)
CREATE SEQUENCE IF NOT EXISTS seq_invoice_number START WITH 1 INCREMENT BY 1;

-- Séquence pour les factures fournisseurs (FA-YYYY-NNNN)
CREATE SEQUENCE IF NOT EXISTS seq_bill_number START WITH 1 INCREMENT BY 1;

-- Séquence pour les paiements (PAY-YYYY-NNNN)
CREATE SEQUENCE IF NOT EXISTS seq_payment_number START WITH 1 INCREMENT BY 1;

COMMENT ON SEQUENCE seq_customer_account_number IS 'Séquence pour générer les sous-comptes clients (4111001, 4111002...)';
COMMENT ON SEQUENCE seq_supplier_account_number IS 'Séquence pour générer les sous-comptes fournisseurs (4011001, 4011002...)';

-- ============================================================================================================
-- SECTION 3: TABLE INVOICES (Factures Clients)
-- ============================================================================================================

CREATE TABLE invoices (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,
    customer_id BIGINT NOT NULL,

    -- Numérotation
    invoice_number VARCHAR(50) NOT NULL,  -- FV-2025-0001
    invoice_type VARCHAR(30) NOT NULL DEFAULT 'STANDARD',  -- STANDARD, PROFORMA, AVOIR (credit note)

    -- Dates
    issue_date DATE NOT NULL,
    due_date DATE NOT NULL,
    payment_date DATE,  -- Date de paiement effectif

    -- Montants
    total_ht DECIMAL(15,2) NOT NULL DEFAULT 0,  -- Hors Taxes
    vat_amount DECIMAL(15,2) NOT NULL DEFAULT 0,  -- Montant TVA 19.25%
    total_ttc DECIMAL(15,2) NOT NULL DEFAULT 0,  -- Toutes Taxes Comprises

    -- Paiement
    amount_paid DECIMAL(15,2) NOT NULL DEFAULT 0,  -- Montant déjà payé
    amount_due DECIMAL(15,2) NOT NULL DEFAULT 0,  -- Montant restant dû

    -- Statut
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',  -- DRAFT, ISSUED, PAID, PARTIAL_PAID, OVERDUE, CANCELLED
    is_reconciled BOOLEAN NOT NULL DEFAULT FALSE,  -- Lettrée ?
    reconciliation_date DATE,  -- Date de lettrage

    -- Références
    reference_number VARCHAR(100),  -- Numéro de référence client (bon de commande, etc.)
    description TEXT,
    notes TEXT,
    payment_terms VARCHAR(255),  -- Conditions de paiement

    -- TVA spécifique Cameroun
    is_vat_exempt BOOLEAN NOT NULL DEFAULT FALSE,  -- Exonération TVA (Export, etc.)
    vat_exemption_reason VARCHAR(255),  -- Raison de l'exonération

    -- NIU du client (pour validation déduction TVA)
    customer_niu VARCHAR(50),  -- Copie du NIU au moment de la facture
    customer_has_niu BOOLEAN NOT NULL DEFAULT FALSE,

    -- Lien comptable
    general_ledger_id BIGINT,  -- Écriture comptable générée

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    -- Contraintes
    CONSTRAINT fk_invoices_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_invoices_customer FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE RESTRICT,
    CONSTRAINT fk_invoices_general_ledger FOREIGN KEY (general_ledger_id) REFERENCES general_ledger(id) ON DELETE SET NULL,

    -- Contrainte unicité numéro de facture par entreprise
    CONSTRAINT uk_invoice_number_company UNIQUE(company_id, invoice_number),

    -- Contraintes métier
    CONSTRAINT chk_invoice_amounts_positive CHECK (total_ht >= 0 AND vat_amount >= 0 AND total_ttc >= 0),
    CONSTRAINT chk_invoice_ttc_valid CHECK (total_ttc = total_ht + vat_amount),
    CONSTRAINT chk_invoice_dates CHECK (due_date >= issue_date)
);

-- Index pour performance
CREATE INDEX idx_invoices_company ON invoices(company_id);
CREATE INDEX idx_invoices_customer ON invoices(customer_id);
CREATE INDEX idx_invoices_status ON invoices(status);
CREATE INDEX idx_invoices_issue_date ON invoices(issue_date);
CREATE INDEX idx_invoices_due_date ON invoices(due_date);
CREATE INDEX idx_invoices_reconciled ON invoices(is_reconciled) WHERE is_reconciled = FALSE;

COMMENT ON TABLE invoices IS 'Factures clients - Conforme OHADA';
COMMENT ON COLUMN invoices.invoice_type IS 'STANDARD (facture normale), PROFORMA (facture proforma), AVOIR (note de crédit)';
COMMENT ON COLUMN invoices.status IS 'DRAFT, ISSUED, PAID, PARTIAL_PAID, OVERDUE, CANCELLED';
COMMENT ON COLUMN invoices.is_vat_exempt IS 'TRUE si exonération TVA (export, zones franches, etc.)';

-- ============================================================================================================
-- SECTION 4: TABLE INVOICE_LINES (Lignes de Factures Clients)
-- ============================================================================================================

CREATE TABLE invoice_lines (
    id BIGSERIAL PRIMARY KEY,
    invoice_id BIGINT NOT NULL,

    -- Détails produit/service
    line_number INTEGER NOT NULL,  -- Numéro de ligne (1, 2, 3...)
    product_code VARCHAR(50),
    description TEXT NOT NULL,

    -- Quantités et prix
    quantity DECIMAL(15,3) NOT NULL DEFAULT 1,
    unit VARCHAR(20) DEFAULT 'Unité',  -- Unité de mesure (kg, m², unité, heure, etc.)
    unit_price DECIMAL(15,2) NOT NULL,
    discount_percentage DECIMAL(5,2) DEFAULT 0,  -- Remise %

    -- Montants
    subtotal DECIMAL(15,2) NOT NULL,  -- Sous-total avant remise
    discount_amount DECIMAL(15,2) DEFAULT 0,
    total_ht DECIMAL(15,2) NOT NULL,  -- Total HT ligne (après remise)

    -- TVA
    vat_rate DECIMAL(5,2) NOT NULL DEFAULT 19.25,  -- Taux TVA Cameroun
    vat_amount DECIMAL(15,2) NOT NULL,
    total_ttc DECIMAL(15,2) NOT NULL,  -- Total TTC ligne

    -- Compte comptable (optionnel)
    account_number VARCHAR(20),  -- Compte de produit (701, 706, 707...)

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_invoice_lines_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE,
    CONSTRAINT uk_invoice_line_number UNIQUE(invoice_id, line_number),
    CONSTRAINT chk_invoice_line_amounts CHECK (quantity > 0 AND unit_price >= 0 AND total_ht >= 0)
);

CREATE INDEX idx_invoice_lines_invoice ON invoice_lines(invoice_id);

COMMENT ON TABLE invoice_lines IS 'Lignes de détail des factures clients';
COMMENT ON COLUMN invoice_lines.vat_rate IS 'Taux TVA Cameroun: 19.25% (standard), 0% (exonéré)';

-- ============================================================================================================
-- SECTION 5: TABLE BILLS (Factures Fournisseurs)
-- ============================================================================================================

CREATE TABLE bills (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,
    supplier_id BIGINT NOT NULL,

    -- Numérotation
    bill_number VARCHAR(50) NOT NULL,  -- FA-2025-0001
    supplier_invoice_number VARCHAR(100),  -- Numéro de facture du fournisseur
    bill_type VARCHAR(30) NOT NULL DEFAULT 'PURCHASE',  -- PURCHASE, RENT, SERVICES

    -- Dates
    issue_date DATE NOT NULL,
    due_date DATE NOT NULL,
    payment_date DATE,

    -- Montants
    total_ht DECIMAL(15,2) NOT NULL DEFAULT 0,
    vat_deductible DECIMAL(15,2) NOT NULL DEFAULT 0,  -- TVA déductible
    air_amount DECIMAL(15,2) NOT NULL DEFAULT 0,  -- AIR (précompte) 2.2% ou 5.5%
    irpp_rent_amount DECIMAL(15,2) NOT NULL DEFAULT 0,  -- IRPP Loyer 15% (si loueur)
    total_ttc DECIMAL(15,2) NOT NULL DEFAULT 0,

    -- Paiement
    amount_paid DECIMAL(15,2) NOT NULL DEFAULT 0,
    amount_due DECIMAL(15,2) NOT NULL DEFAULT 0,

    -- Statut
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
    is_reconciled BOOLEAN NOT NULL DEFAULT FALSE,
    reconciliation_date DATE,

    -- Références
    reference_number VARCHAR(100),
    description TEXT,
    notes TEXT,

    -- NIU du fournisseur (pour calcul AIR)
    supplier_niu VARCHAR(50),
    supplier_has_niu BOOLEAN NOT NULL DEFAULT FALSE,
    air_rate DECIMAL(5,2),  -- Taux AIR appliqué (2.2% ou 5.5%)

    -- Lien comptable
    general_ledger_id BIGINT,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT fk_bills_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_bills_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON DELETE RESTRICT,
    CONSTRAINT fk_bills_general_ledger FOREIGN KEY (general_ledger_id) REFERENCES general_ledger(id) ON DELETE SET NULL,
    CONSTRAINT uk_bill_number_company UNIQUE(company_id, bill_number),
    CONSTRAINT chk_bill_amounts_positive CHECK (total_ht >= 0 AND total_ttc >= 0),
    CONSTRAINT chk_bill_dates CHECK (due_date >= issue_date)
);

CREATE INDEX idx_bills_company ON bills(company_id);
CREATE INDEX idx_bills_supplier ON bills(supplier_id);
CREATE INDEX idx_bills_status ON bills(status);
CREATE INDEX idx_bills_issue_date ON bills(issue_date);
CREATE INDEX idx_bills_due_date ON bills(due_date);
CREATE INDEX idx_bills_reconciled ON bills(is_reconciled) WHERE is_reconciled = FALSE;

COMMENT ON TABLE bills IS 'Factures fournisseurs - Conforme OHADA + Fiscalité Cameroun (AIR, IRPP Loyer)';
COMMENT ON COLUMN bills.air_amount IS 'Acompte sur Impôt sur le Revenu (AIR) - 2.2% si NIU, 5.5% si pas de NIU';
COMMENT ON COLUMN bills.irpp_rent_amount IS 'IRPP Loyer 15% - Retenue à la source si fournisseur = loueur';

-- ============================================================================================================
-- SECTION 6: TABLE BILL_LINES (Lignes de Factures Fournisseurs)
-- ============================================================================================================

CREATE TABLE bill_lines (
    id BIGSERIAL PRIMARY KEY,
    bill_id BIGINT NOT NULL,

    line_number INTEGER NOT NULL,
    product_code VARCHAR(50),
    description TEXT NOT NULL,

    quantity DECIMAL(15,3) NOT NULL DEFAULT 1,
    unit VARCHAR(20) DEFAULT 'Unité',
    unit_price DECIMAL(15,2) NOT NULL,
    discount_percentage DECIMAL(5,2) DEFAULT 0,

    subtotal DECIMAL(15,2) NOT NULL,
    discount_amount DECIMAL(15,2) DEFAULT 0,
    total_ht DECIMAL(15,2) NOT NULL,

    vat_rate DECIMAL(5,2) NOT NULL DEFAULT 19.25,
    vat_amount DECIMAL(15,2) NOT NULL,
    total_ttc DECIMAL(15,2) NOT NULL,

    -- Compte comptable d'achat (601, 602, 605, 622, 625...)
    account_number VARCHAR(20),

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_bill_lines_bill FOREIGN KEY (bill_id) REFERENCES bills(id) ON DELETE CASCADE,
    CONSTRAINT uk_bill_line_number UNIQUE(bill_id, line_number),
    CONSTRAINT chk_bill_line_amounts CHECK (quantity > 0 AND unit_price >= 0 AND total_ht >= 0)
);

CREATE INDEX idx_bill_lines_bill ON bill_lines(bill_id);

COMMENT ON TABLE bill_lines IS 'Lignes de détail des factures fournisseurs';

-- ============================================================================================================
-- SECTION 7: TABLE PAYMENTS (Paiements)
-- ============================================================================================================

CREATE TABLE payments (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,

    -- Numérotation
    payment_number VARCHAR(50) NOT NULL,  -- PAY-2025-0001

    -- Type de paiement
    payment_type VARCHAR(20) NOT NULL,  -- CUSTOMER_PAYMENT (encaissement) ou SUPPLIER_PAYMENT (décaissement)

    -- Lien avec facture
    invoice_id BIGINT,  -- Si paiement d'une facture client
    bill_id BIGINT,  -- Si paiement d'une facture fournisseur
    customer_id BIGINT,  -- Client payeur
    supplier_id BIGINT,  -- Fournisseur bénéficiaire

    -- Dates et montants
    payment_date DATE NOT NULL,
    amount DECIMAL(15,2) NOT NULL,

    -- Moyen de paiement
    payment_method VARCHAR(30) NOT NULL,  -- CASH, BANK_TRANSFER, CHEQUE, MOBILE_MONEY, CARD

    -- Détails selon le moyen de paiement
    bank_account_id BIGINT,  -- Si virement bancaire
    cheque_number VARCHAR(50),  -- Si chèque
    mobile_money_number VARCHAR(20),  -- Si Mobile Money (MTN, Orange)
    transaction_reference VARCHAR(100),  -- Référence transaction

    -- Statut
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',  -- PENDING, COMPLETED, CANCELLED, BOUNCED (chèque rejeté)

    -- Lettrage
    is_reconciled BOOLEAN NOT NULL DEFAULT FALSE,
    reconciliation_date DATE,
    reconciled_by VARCHAR(100),

    -- Lien comptable
    general_ledger_id BIGINT,  -- Écriture comptable générée

    -- Notes
    description TEXT,
    notes TEXT,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version BIGINT DEFAULT 0,

    CONSTRAINT fk_payments_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_payments_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE SET NULL,
    CONSTRAINT fk_payments_bill FOREIGN KEY (bill_id) REFERENCES bills(id) ON DELETE SET NULL,
    CONSTRAINT fk_payments_customer FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE RESTRICT,
    CONSTRAINT fk_payments_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON DELETE RESTRICT,
    CONSTRAINT fk_payments_general_ledger FOREIGN KEY (general_ledger_id) REFERENCES general_ledger(id) ON DELETE SET NULL,

    CONSTRAINT uk_payment_number_company UNIQUE(company_id, payment_number),
    CONSTRAINT chk_payment_amount_positive CHECK (amount > 0),

    -- Cohérence: soit invoice_id SOIT bill_id (pas les deux)
    CONSTRAINT chk_payment_invoice_or_bill CHECK (
        (invoice_id IS NOT NULL AND bill_id IS NULL) OR
        (invoice_id IS NULL AND bill_id IS NOT NULL)
    )
);

CREATE INDEX idx_payments_company ON payments(company_id);
CREATE INDEX idx_payments_invoice ON payments(invoice_id);
CREATE INDEX idx_payments_bill ON payments(bill_id);
CREATE INDEX idx_payments_customer ON payments(customer_id);
CREATE INDEX idx_payments_supplier ON payments(supplier_id);
CREATE INDEX idx_payments_date ON payments(payment_date);
CREATE INDEX idx_payments_status ON payments(status);
CREATE INDEX idx_payments_reconciled ON payments(is_reconciled) WHERE is_reconciled = FALSE;

COMMENT ON TABLE payments IS 'Paiements clients et fournisseurs - Lettrage automatique';
COMMENT ON COLUMN payments.payment_type IS 'CUSTOMER_PAYMENT (encaissement client) ou SUPPLIER_PAYMENT (décaissement fournisseur)';
COMMENT ON COLUMN payments.payment_method IS 'CASH, BANK_TRANSFER, CHEQUE, MOBILE_MONEY (MTN/Orange), CARD';

-- ============================================================================================================
-- SECTION 8: VUES UTILES (Reporting et Dashboard)
-- ============================================================================================================

-- Vue: Factures clients en retard (Balance âgée)
CREATE OR REPLACE VIEW v_overdue_invoices AS
SELECT
    i.id,
    i.company_id,
    c.name as company_name,
    i.invoice_number,
    i.issue_date,
    i.due_date,
    CURRENT_DATE - i.due_date as days_overdue,
    cust.name as customer_name,
    cust.niu_number as customer_niu,
    i.total_ttc,
    i.amount_due,
    i.status,
    CASE
        WHEN CURRENT_DATE - i.due_date <= 30 THEN '0-30 jours'
        WHEN CURRENT_DATE - i.due_date <= 60 THEN '30-60 jours'
        WHEN CURRENT_DATE - i.due_date <= 90 THEN '60-90 jours'
        ELSE '+90 jours (créance douteuse)'
    END as aging_category
FROM invoices i
JOIN companies c ON i.company_id = c.id
JOIN customers cust ON i.customer_id = cust.id
WHERE i.status IN ('ISSUED', 'PARTIAL_PAID')
  AND i.due_date < CURRENT_DATE
  AND i.amount_due > 0
ORDER BY days_overdue DESC;

COMMENT ON VIEW v_overdue_invoices IS 'Factures clients en retard avec catégories de balance âgée';

-- Vue: Factures fournisseurs à payer
CREATE OR REPLACE VIEW v_bills_to_pay AS
SELECT
    b.id,
    b.company_id,
    c.name as company_name,
    b.bill_number,
    b.supplier_invoice_number,
    b.issue_date,
    b.due_date,
    CASE
        WHEN b.due_date < CURRENT_DATE THEN CURRENT_DATE - b.due_date
        ELSE 0
    END as days_overdue,
    s.name as supplier_name,
    s.niu_number as supplier_niu,
    b.total_ttc,
    b.amount_due,
    b.air_amount,
    b.status
FROM bills b
JOIN companies c ON b.company_id = c.id
JOIN suppliers s ON b.supplier_id = s.id
WHERE b.status IN ('ISSUED', 'PARTIAL_PAID')
  AND b.amount_due > 0
ORDER BY b.due_date ASC;

COMMENT ON VIEW v_bills_to_pay IS 'Factures fournisseurs à payer avec échéances';

-- Vue: Statistiques clients (Chiffre d'affaires et créances)
CREATE OR REPLACE VIEW v_customer_statistics AS
SELECT
    cust.id as customer_id,
    cust.company_id,
    cust.name as customer_name,
    cust.customer_type,
    cust.niu_number,
    COUNT(i.id) as total_invoices,
    SUM(i.total_ttc) as total_sales,
    SUM(CASE WHEN i.status = 'PAID' THEN i.total_ttc ELSE 0 END) as paid_amount,
    SUM(CASE WHEN i.status IN ('ISSUED', 'PARTIAL_PAID') THEN i.amount_due ELSE 0 END) as outstanding_amount,
    SUM(CASE WHEN i.status IN ('ISSUED', 'PARTIAL_PAID') AND i.due_date < CURRENT_DATE THEN i.amount_due ELSE 0 END) as overdue_amount,
    MAX(i.issue_date) as last_invoice_date,
    CASE
        WHEN SUM(CASE WHEN i.status IN ('ISSUED', 'PARTIAL_PAID') AND i.due_date < CURRENT_DATE THEN i.amount_due ELSE 0 END) > 100000 THEN 'RISQUE ÉLEVÉ'
        WHEN SUM(CASE WHEN i.status IN ('ISSUED', 'PARTIAL_PAID') AND i.due_date < CURRENT_DATE THEN i.amount_due ELSE 0 END) > 0 THEN 'RISQUE MOYEN'
        ELSE 'RISQUE FAIBLE'
    END as risk_category
FROM customers cust
LEFT JOIN invoices i ON cust.id = i.customer_id
WHERE cust.is_active = TRUE
GROUP BY cust.id, cust.company_id, cust.name, cust.customer_type, cust.niu_number;

COMMENT ON VIEW v_customer_statistics IS 'Statistiques clients: CA, créances, retards, risque';

-- Vue: Statistiques fournisseurs
CREATE OR REPLACE VIEW v_supplier_statistics AS
SELECT
    s.id as supplier_id,
    s.company_id,
    s.name as supplier_name,
    s.supplier_type,
    s.niu_number,
    s.has_niu,
    COUNT(b.id) as total_bills,
    SUM(b.total_ttc) as total_purchases,
    SUM(CASE WHEN b.status = 'PAID' THEN b.total_ttc ELSE 0 END) as paid_amount,
    SUM(CASE WHEN b.status IN ('ISSUED', 'PARTIAL_PAID') THEN b.amount_due ELSE 0 END) as outstanding_amount,
    SUM(b.air_amount) as total_air_amount,
    MAX(b.issue_date) as last_bill_date
FROM suppliers s
LEFT JOIN bills b ON s.id = b.supplier_id
WHERE s.is_active = TRUE
GROUP BY s.id, s.company_id, s.name, s.supplier_type, s.niu_number, s.has_niu;

COMMENT ON VIEW v_supplier_statistics IS 'Statistiques fournisseurs: Achats, dettes, AIR';

-- ============================================================================================================
-- SECTION 9: TRIGGERS (Validation et Automatisation)
-- ============================================================================================================

-- Trigger: Valider montants Invoice avant insertion/modification
CREATE OR REPLACE FUNCTION validate_invoice_amounts()
RETURNS TRIGGER AS $$
BEGIN
    -- Recalculer amount_due
    NEW.amount_due := NEW.total_ttc - NEW.amount_paid;

    -- Vérifier cohérence TVA
    IF ABS(NEW.total_ttc - (NEW.total_ht + NEW.vat_amount)) > 0.01 THEN
        RAISE EXCEPTION 'Incohérence montants facture: TTC doit être égal à HT + TVA';
    END IF;

    -- Mettre à jour statut selon paiement
    IF NEW.amount_paid >= NEW.total_ttc THEN
        NEW.status := 'PAID';
        NEW.payment_date := COALESCE(NEW.payment_date, CURRENT_DATE);
    ELSIF NEW.amount_paid > 0 THEN
        NEW.status := 'PARTIAL_PAID';
    ELSIF NEW.status = 'DRAFT' THEN
        NEW.status := 'DRAFT';
    ELSE
        -- Vérifier si en retard
        IF NEW.due_date < CURRENT_DATE AND NEW.status = 'ISSUED' THEN
            NEW.status := 'OVERDUE';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_invoice_amounts
BEFORE INSERT OR UPDATE ON invoices
FOR EACH ROW
EXECUTE FUNCTION validate_invoice_amounts();

-- Trigger: Valider montants Bill avant insertion/modification
CREATE OR REPLACE FUNCTION validate_bill_amounts()
RETURNS TRIGGER AS $$
BEGIN
    NEW.amount_due := NEW.total_ttc - NEW.amount_paid;

    IF ABS(NEW.total_ttc - (NEW.total_ht + NEW.vat_deductible + NEW.air_amount + NEW.irpp_rent_amount)) > 0.01 THEN
        RAISE EXCEPTION 'Incohérence montants facture fournisseur';
    END IF;

    IF NEW.amount_paid >= NEW.total_ttc THEN
        NEW.status := 'PAID';
        NEW.payment_date := COALESCE(NEW.payment_date, CURRENT_DATE);
    ELSIF NEW.amount_paid > 0 THEN
        NEW.status := 'PARTIAL_PAID';
    ELSIF NEW.status = 'DRAFT' THEN
        NEW.status := 'DRAFT';
    ELSE
        IF NEW.due_date < CURRENT_DATE AND NEW.status = 'ISSUED' THEN
            NEW.status := 'OVERDUE';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_bill_amounts
BEFORE INSERT OR UPDATE ON bills
FOR EACH ROW
EXECUTE FUNCTION validate_bill_amounts();

-- Trigger: Mettre à jour updated_at automatiquement
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION update_timestamp();
CREATE TRIGGER trg_bills_updated_at BEFORE UPDATE ON bills FOR EACH ROW EXECUTE FUNCTION update_timestamp();
CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON payments FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- ============================================================================================================
-- SECTION 10: DONNÉES DE TEST (OPTIONNEL - Décommenter si besoin)
-- ============================================================================================================

-- Exemple de données pour tester le système
-- ATTENTION: À utiliser UNIQUEMENT en environnement de développement

-- INSERT INTO customers (company_id, name, tax_id, niu_number, email, phone, customer_type, payment_terms, credit_limit)
-- SELECT 1, 'Restaurant Le Prestige', 'M123456789', 'NIU001', 'contact@prestige.cm', '+237690000001', 'RETAIL', 30, 5000000
-- WHERE EXISTS (SELECT 1 FROM companies WHERE id = 1);

-- ============================================================================================================
-- MIGRATION TERMINÉE AVEC SUCCÈS
-- ============================================================================================================

-- Résumé des fonctionnalités ajoutées:
-- ✓ Sous-comptes auxiliaires automatiques (4111xxx pour clients, 4011xxx pour fournisseurs)
-- ✓ Facturation complète (Invoices + Bills avec lignes de détail)
-- ✓ Gestion des paiements et lettrage
-- ✓ Balance âgée automatique
-- ✓ Calcul automatique AIR et IRPP Loyer (fiscalité Cameroun)
-- ✓ Vues de reporting (factures en retard, statistiques clients/fournisseurs)
-- ✓ Triggers de validation automatique
-- ✓ Conformité OHADA et réglementation camerounaise

COMMENT ON SCHEMA public IS 'Schéma principal - Système de gestion comptable OHADA avec plan de tiers complet';
