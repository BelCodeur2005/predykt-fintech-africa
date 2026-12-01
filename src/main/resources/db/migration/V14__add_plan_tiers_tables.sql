-- =====================================================
-- V10: Plan Tiers - Gestion des Clients et Fournisseurs
-- =====================================================
-- Date: 2025-12-07
-- Description:
--   - Création de la table customers (clients)
--   - Ajout des colonnes customer_id et supplier_id dans general_ledger (OPTIONNEL)
--   - Ces colonnes sont NULLABLES pour rétrocompatibilité
--   - Le système fonctionne SANS ces références (utilise description)
-- =====================================================

-- =====================================================
-- Table: customers (Clients)
-- =====================================================
CREATE TABLE IF NOT EXISTS customers (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,
    name VARCHAR(200) NOT NULL,
    tax_id VARCHAR(50),
    niu_number VARCHAR(50),
    has_niu BOOLEAN NOT NULL DEFAULT FALSE,
    email VARCHAR(100),
    phone VARCHAR(20),
    address TEXT,
    city VARCHAR(100),
    country VARCHAR(2) DEFAULT 'CM',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    customer_type VARCHAR(50),  -- RETAIL, WHOLESALE, EXPORT, GOVERNMENT
    payment_terms INTEGER DEFAULT 30,
    credit_limit DECIMAL(15, 2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_customers_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE
);

-- Index pour améliorer les performances des requêtes
CREATE INDEX idx_customers_company ON customers(company_id);
CREATE INDEX idx_customers_niu ON customers(niu_number);
CREATE INDEX idx_customers_active ON customers(is_active);
CREATE INDEX idx_customers_name ON customers(name);

-- Contrainte unique: nom du client unique par entreprise
CREATE UNIQUE INDEX idx_customers_company_name ON customers(company_id, LOWER(name));

-- Commentaires
COMMENT ON TABLE customers IS 'Table des clients (plan tiers) - OPTIONNELLE';
COMMENT ON COLUMN customers.niu_number IS 'Numéro d''Identification Unique - Cameroun';
COMMENT ON COLUMN customers.customer_type IS 'Type: RETAIL, WHOLESALE, EXPORT, GOVERNMENT';
COMMENT ON COLUMN customers.credit_limit IS 'Limite de crédit autorisée en XAF';

-- =====================================================
-- Mise à jour de la table general_ledger
-- =====================================================
-- Ajout des colonnes optionnelles customer_id et supplier_id
-- Ces colonnes sont NULLABLES pour assurer la rétrocompatibilité
ALTER TABLE general_ledger
ADD COLUMN IF NOT EXISTS customer_id BIGINT NULL,
ADD COLUMN IF NOT EXISTS supplier_id BIGINT NULL;

-- Ajout des contraintes de clé étrangère (OPTIONNELLES)
ALTER TABLE general_ledger
ADD CONSTRAINT fk_general_ledger_customer
    FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;

ALTER TABLE general_ledger
ADD CONSTRAINT fk_general_ledger_supplier
    FOREIGN KEY (supplier_id) REFERENCES suppliers(id) ON DELETE SET NULL;

-- Index pour améliorer les performances
CREATE INDEX IF NOT EXISTS idx_gl_customer ON general_ledger(customer_id) WHERE customer_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_gl_supplier ON general_ledger(supplier_id) WHERE supplier_id IS NOT NULL;

-- Commentaires
COMMENT ON COLUMN general_ledger.customer_id IS 'Référence optionnelle vers le client (plan tiers)';
COMMENT ON COLUMN general_ledger.supplier_id IS 'Référence optionnelle vers le fournisseur (plan tiers)';

-- =====================================================
-- Fonction trigger pour mettre à jour updated_at
-- =====================================================
CREATE OR REPLACE FUNCTION update_customers_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour la table customers
CREATE TRIGGER trigger_customers_updated_at
BEFORE UPDATE ON customers
FOR EACH ROW
EXECUTE FUNCTION update_customers_updated_at();

-- =====================================================
-- Migration terminée avec succès
-- =====================================================
-- Note importante:
-- Les colonnes customer_id et supplier_id dans general_ledger sont OPTIONNELLES.
-- Si elles sont NULL, le système utilise le champ "description" pour identifier le tiers.
-- Cela garantit que le système fonctionne sans problème même si un utilisateur
-- ne souhaite pas utiliser le plan tiers.
-- =====================================================
