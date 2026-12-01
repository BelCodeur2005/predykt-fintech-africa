-- Migration V7: Tables pour l'import d'activités flexible avec templates personnalisés
-- Crée les tables pour gérer les règles de mapping et les templates d'import

-- =====================================================
-- Table: activity_mapping_rules
-- Description: Règles de mapping activité → compte OHADA par entreprise
-- =====================================================
CREATE TABLE IF NOT EXISTS activity_mapping_rules (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,

    -- Règle de matching
    activity_keyword VARCHAR(255) NOT NULL,      -- Mot-clé à rechercher (ex: "vente", "sales", "chiffre affaires")
    match_type VARCHAR(20) DEFAULT 'CONTAINS',   -- CONTAINS, EXACT, STARTS_WITH, ENDS_WITH, REGEX
    case_sensitive BOOLEAN DEFAULT FALSE,

    -- Mapping
    account_number VARCHAR(20) NOT NULL,         -- Compte OHADA cible (ex: "701")
    journal_code VARCHAR(10),                    -- Code journal suggéré (VE, AC, etc.)

    -- Métadonnées
    priority INTEGER DEFAULT 0,                  -- Plus la priorité est élevée, plus la règle est prioritaire
    is_active BOOLEAN DEFAULT TRUE,
    confidence_score INTEGER DEFAULT 100,        -- Score de confiance (0-100)

    -- Apprentissage automatique (futur)
    usage_count INTEGER DEFAULT 0,               -- Nombre de fois utilisée
    last_used_at TIMESTAMP,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_by BIGINT,                           -- User ID

    CONSTRAINT fk_mapping_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_mapping_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

CREATE INDEX idx_mapping_company ON activity_mapping_rules(company_id);
CREATE INDEX idx_mapping_keyword ON activity_mapping_rules(activity_keyword);
CREATE INDEX idx_mapping_active ON activity_mapping_rules(is_active);
CREATE INDEX idx_mapping_priority ON activity_mapping_rules(priority DESC);

-- =====================================================
-- Table: activity_import_templates
-- Description: Templates personnalisés pour l'import d'activités
-- =====================================================
CREATE TABLE IF NOT EXISTS activity_import_templates (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,

    -- Identité du template
    template_name VARCHAR(255) NOT NULL,
    description TEXT,
    is_default BOOLEAN DEFAULT FALSE,            -- Template par défaut pour cette entreprise
    is_active BOOLEAN DEFAULT TRUE,

    -- Configuration du fichier
    file_format VARCHAR(20) DEFAULT 'CSV',       -- CSV, EXCEL, JSON
    separator CHAR(1) DEFAULT ';',               -- Pour CSV: ; ou ,
    encoding VARCHAR(20) DEFAULT 'UTF-8',
    has_header BOOLEAN DEFAULT TRUE,
    skip_rows INTEGER DEFAULT 0,                 -- Nombre de lignes à ignorer au début

    -- Configuration Excel spécifique
    worksheet_name VARCHAR(255),                 -- Nom de l'onglet Excel
    start_row INTEGER,                           -- Ligne de début
    end_row INTEGER,                             -- Ligne de fin (null = jusqu'à la fin)

    -- Mapping des colonnes (JSON)
    column_mapping JSONB NOT NULL,               -- Structure: {"date": {"columnIndex": 0, "dateFormat": "dd/MM/yyyy"}, ...}

    -- Règles de validation (JSON)
    validation_rules JSONB,                      -- Structure: [{"column": "amount", "rule": "NOT_ZERO"}, ...]

    -- Transformations (JSON)
    transformations JSONB,                       -- Structure: [{"column": "amount", "type": "MULTIPLY", "factor": -1}, ...]

    -- Statistiques d'utilisation
    usage_count INTEGER DEFAULT 0,
    last_used_at TIMESTAMP,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_by BIGINT,

    CONSTRAINT fk_template_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_template_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL,
    CONSTRAINT unique_template_name UNIQUE(company_id, template_name)
);

CREATE INDEX idx_template_company ON activity_import_templates(company_id);
CREATE INDEX idx_template_default ON activity_import_templates(company_id, is_default) WHERE is_default = TRUE;
CREATE INDEX idx_template_active ON activity_import_templates(is_active);

-- =====================================================
-- Table: activity_import_history
-- Description: Historique des imports d'activités
-- =====================================================
CREATE TABLE IF NOT EXISTS activity_import_history (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL,
    template_id BIGINT,

    -- Informations du fichier
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT,                            -- Taille en bytes
    file_format VARCHAR(20),

    -- Résultats de l'import
    total_rows INTEGER DEFAULT 0,
    success_count INTEGER DEFAULT 0,
    error_count INTEGER DEFAULT 0,
    warning_count INTEGER DEFAULT 0,

    -- Détails (JSON)
    errors JSONB,                                -- Liste des erreurs
    warnings JSONB,                              -- Liste des warnings

    -- Statut
    status VARCHAR(20) DEFAULT 'PENDING',        -- PENDING, PROCESSING, COMPLETED, FAILED, CANCELLED
    started_at TIMESTAMP,
    completed_at TIMESTAMP,

    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_by BIGINT,

    CONSTRAINT fk_history_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT fk_history_template FOREIGN KEY (template_id) REFERENCES activity_import_templates(id) ON DELETE SET NULL,
    CONSTRAINT fk_history_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
);

CREATE INDEX idx_history_company ON activity_import_history(company_id);
CREATE INDEX idx_history_template ON activity_import_history(template_id);
CREATE INDEX idx_history_status ON activity_import_history(status);
CREATE INDEX idx_history_created ON activity_import_history(created_at DESC);

-- =====================================================
-- Trigger pour mise à jour automatique du updated_at
-- =====================================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_activity_mapping_rules_updated_at BEFORE UPDATE ON activity_mapping_rules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_activity_import_templates_updated_at BEFORE UPDATE ON activity_import_templates
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- Trigger pour assurer un seul template par défaut
-- =====================================================
CREATE OR REPLACE FUNCTION ensure_single_default_template()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.is_default = TRUE THEN
        -- Désactiver tous les autres templates par défaut pour cette entreprise
        UPDATE activity_import_templates
        SET is_default = FALSE
        WHERE company_id = NEW.company_id
          AND id != NEW.id
          AND is_default = TRUE;
    END IF;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER ensure_single_default_template_trigger
    BEFORE INSERT OR UPDATE ON activity_import_templates
    FOR EACH ROW
    WHEN (NEW.is_default = TRUE)
    EXECUTE FUNCTION ensure_single_default_template();

-- =====================================================
-- Données de démarrage: Règles de mapping OHADA par défaut
-- =====================================================
-- Ces règles seront copiées pour chaque nouvelle entreprise

CREATE TABLE IF NOT EXISTS default_activity_mappings (
    id SERIAL PRIMARY KEY,
    activity_keyword VARCHAR(255) NOT NULL,
    account_number VARCHAR(20) NOT NULL,
    journal_code VARCHAR(10),
    match_type VARCHAR(20) DEFAULT 'CONTAINS',
    priority INTEGER DEFAULT 0,
    category VARCHAR(50)  -- SALES, PURCHASES, EXPENSES, ASSETS, etc.
);

-- Ventes et Produits
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('vente', '701', 'VE', 100, 'SALES'),
('sales', '701', 'VE', 100, 'SALES'),
('chiffre affaires', '701', 'VE', 100, 'SALES'),
('chiffre d''affaires', '701', 'VE', 100, 'SALES'),
('revenue', '701', 'VE', 100, 'SALES'),
('wholesale', '701', 'VE', 90, 'SALES'),
('retail', '701', 'VE', 90, 'SALES'),
('export', '701', 'VE', 90, 'SALES'),
('service', '706', 'VE', 80, 'SALES'),
('prestation', '706', 'VE', 80, 'SALES'),
('honoraires', '706', 'VE', 80, 'SALES'),
('fees', '706', 'VE', 80, 'SALES');

-- Achats
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('achat', '601', 'AC', 100, 'PURCHASES'),
('purchase', '601', 'AC', 100, 'PURCHASES'),
('matière première', '601', 'AC', 90, 'PURCHASES'),
('raw material', '601', 'AC', 90, 'PURCHASES'),
('marchandise', '601', 'AC', 90, 'PURCHASES'),
('fourniture', '605', 'AC', 80, 'PURCHASES'),
('emballage', '602', 'AC', 80, 'PURCHASES'),
('packaging', '602', 'AC', 80, 'PURCHASES');

-- Charges de personnel
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('salaire', '661', 'OD', 100, 'EXPENSES'),
('salary', '661', 'OD', 100, 'EXPENSES'),
('salaries', '661', 'OD', 100, 'EXPENSES'),
('labor', '661', 'OD', 100, 'EXPENSES'),
('rémunération', '661', 'OD', 100, 'EXPENSES'),
('paie', '661', 'OD', 100, 'EXPENSES'),
('charge sociale', '663', 'OD', 90, 'EXPENSES'),
('cotisation', '663', 'OD', 90, 'EXPENSES');

-- Charges externes
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('loyer', '622', 'OD', 100, 'EXPENSES'),
('rent', '622', 'OD', 100, 'EXPENSES'),
('électricité', '624', 'OD', 90, 'EXPENSES'),
('eau', '624', 'OD', 90, 'EXPENSES'),
('utilities', '624', 'OD', 90, 'EXPENSES'),
('entretien', '625', 'OD', 90, 'EXPENSES'),
('maintenance', '625', 'OD', 90, 'EXPENSES'),
('réparation', '625', 'OD', 90, 'EXPENSES'),
('publicité', '627', 'OD', 90, 'EXPENSES'),
('marketing', '627', 'OD', 90, 'EXPENSES'),
('transport', '628', 'OD', 90, 'EXPENSES'),
('logistique', '628', 'OD', 90, 'EXPENSES'),
('distribution', '628', 'OD', 90, 'EXPENSES'),
('honoraire', '632', 'OD', 90, 'EXPENSES'),
('professional fees', '632', 'OD', 90, 'EXPENSES'),
('assurance', '625', 'OD', 80, 'EXPENSES'),
('insurance', '625', 'OD', 80, 'EXPENSES');

-- Amortissements
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('amortissement', '681', 'OD', 100, 'EXPENSES'),
('depreciation', '681', 'OD', 100, 'EXPENSES'),
('dotation', '681', 'OD', 100, 'EXPENSES');

-- Immobilisations (Capex)
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('capex', '24', 'AC', 100, 'ASSETS'),
('immobilisation', '24', 'AC', 100, 'ASSETS'),
('equipment', '24', 'AC', 100, 'ASSETS'),
('équipement', '24', 'AC', 100, 'ASSETS'),
('machinery', '24', 'AC', 100, 'ASSETS'),
('matériel', '24', 'AC', 100, 'ASSETS'),
('véhicule', '245', 'AC', 90, 'ASSETS'),
('vehicle', '245', 'AC', 90, 'ASSETS');

-- Financement
INSERT INTO default_activity_mappings (activity_keyword, account_number, journal_code, priority, category) VALUES
('emprunt', '16', 'BQ', 100, 'FINANCING'),
('loan', '16', 'BQ', 100, 'FINANCING'),
('financing', '16', 'BQ', 100, 'FINANCING'),
('crédit', '16', 'BQ', 100, 'FINANCING');

COMMENT ON TABLE activity_mapping_rules IS 'Règles de mapping personnalisées activité → compte OHADA par entreprise';
COMMENT ON TABLE activity_import_templates IS 'Templates personnalisés pour l''import d''activités (CSV, Excel, etc.)';
COMMENT ON TABLE activity_import_history IS 'Historique et statistiques des imports d''activités';
COMMENT ON TABLE default_activity_mappings IS 'Règles de mapping OHADA par défaut (copiées pour nouvelles entreprises)';
