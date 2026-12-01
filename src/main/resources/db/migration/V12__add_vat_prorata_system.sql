-- ============================================
-- Migration V12: Système de Prorata de TVA
-- ============================================
-- Description: Crée les tables pour le calcul et l'application du prorata de TVA
--              Conforme au CGI Cameroun Art. 133 (activités mixtes taxables/exonérées)
-- Auteur: Système de gestion TVA PREDYKT
-- Date: 2025-01-04
-- ============================================

-- ============================================
-- TABLE 1: VAT_PRORATA (Prorata de TVA par année)
-- ============================================

CREATE TABLE IF NOT EXISTS vat_prorata (
    id BIGSERIAL PRIMARY KEY,

    -- Entreprise concernée (MULTI-TENANT)
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,

    -- Année fiscale
    fiscal_year INTEGER NOT NULL,

    -- Chiffres d'affaires (en FCFA)
    taxable_turnover NUMERIC(20, 2) NOT NULL DEFAULT 0,      -- CA taxable (ventes soumises à TVA)
    exempt_turnover NUMERIC(20, 2) NOT NULL DEFAULT 0,       -- CA exonéré (exports, hors champ TVA)
    total_turnover NUMERIC(20, 2) NOT NULL DEFAULT 0,        -- CA total

    -- Prorata calculé (0.00 à 1.00, ex: 0.80 = 80%)
    prorata_rate NUMERIC(5, 4) NOT NULL DEFAULT 1.0000 CHECK (prorata_rate >= 0 AND prorata_rate <= 1),

    -- Type de prorata
    prorata_type VARCHAR(20) NOT NULL DEFAULT 'PROVISIONAL', -- PROVISIONAL (provisoire), DEFINITIVE (définitif)

    -- Statut
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    is_locked BOOLEAN NOT NULL DEFAULT FALSE,                -- Verrouillé après clôture fiscale

    -- Dates
    calculation_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    locked_at TIMESTAMP,
    locked_by VARCHAR(100),

    -- Notes
    notes TEXT,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_by VARCHAR(100),

    -- Contrainte : Un seul prorata actif par company/année
    CONSTRAINT uk_vat_prorata_company_year UNIQUE (company_id, fiscal_year, is_active)
);

-- Index pour performance
CREATE INDEX idx_vat_prorata_company ON vat_prorata(company_id);
CREATE INDEX idx_vat_prorata_year ON vat_prorata(fiscal_year);
CREATE INDEX idx_vat_prorata_active ON vat_prorata(is_active);

-- ============================================
-- TABLE 2: VAT_RECOVERY_CALCULATION (Calculs de TVA récupérable)
-- ============================================

CREATE TABLE IF NOT EXISTS vat_recovery_calculation (
    id BIGSERIAL PRIMARY KEY,

    -- Entreprise concernée (MULTI-TENANT)
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,

    -- Référence à l'écriture comptable (optionnel si calcul hors écriture)
    general_ledger_id BIGINT REFERENCES general_ledger(id) ON DELETE SET NULL,

    -- Compte et description
    account_number VARCHAR(20) NOT NULL,
    description TEXT,

    -- Montants de base
    ht_amount NUMERIC(20, 2) NOT NULL,                       -- Montant HT
    vat_amount NUMERIC(20, 2) NOT NULL,                      -- Montant TVA total
    vat_rate NUMERIC(5, 2) NOT NULL,                         -- Taux TVA (19.25 au Cameroun)

    -- ÉTAPE 1: Récupérabilité par nature de dépense
    recovery_category VARCHAR(50) NOT NULL,                  -- VATRecoverableCategory
    recovery_by_nature_rate NUMERIC(5, 4) NOT NULL,          -- Taux récup. par nature (0.00 à 1.00)
    recoverable_by_nature NUMERIC(20, 2) NOT NULL,           -- TVA récup. par nature

    -- ÉTAPE 2: Application du prorata (activités mixtes)
    prorata_id BIGINT REFERENCES vat_prorata(id) ON DELETE SET NULL,
    prorata_rate NUMERIC(5, 4),                              -- Prorata appliqué (peut être NULL si 100%)
    recoverable_with_prorata NUMERIC(20, 2) NOT NULL,        -- TVA récup. après prorata

    -- RÉSULTAT FINAL
    recoverable_vat NUMERIC(20, 2) NOT NULL,                 -- TVA récupérable finale
    non_recoverable_vat NUMERIC(20, 2) NOT NULL,             -- TVA non récupérable (→ charge ou immo)

    -- Métadonnées de détection
    applied_rule_id BIGINT REFERENCES recoverability_rules(id) ON DELETE SET NULL,
    detection_confidence INTEGER,                             -- Confiance de la règle (0-100)
    detection_reason TEXT,                                    -- Explication

    -- Date et statut
    calculation_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fiscal_year INTEGER NOT NULL,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100)
);

-- Index pour performance
CREATE INDEX idx_vat_calc_company ON vat_recovery_calculation(company_id);
CREATE INDEX idx_vat_calc_gl ON vat_recovery_calculation(general_ledger_id);
CREATE INDEX idx_vat_calc_year ON vat_recovery_calculation(fiscal_year);
CREATE INDEX idx_vat_calc_account ON vat_recovery_calculation(account_number);
CREATE INDEX idx_vat_calc_prorata ON vat_recovery_calculation(prorata_id);

-- ============================================
-- TABLE 3: VAT_PRORATA_HISTORY (Historique des régularisations)
-- ============================================

CREATE TABLE IF NOT EXISTS vat_prorata_history (
    id BIGSERIAL PRIMARY KEY,

    -- Prorata concerné
    prorata_id BIGINT NOT NULL REFERENCES vat_prorata(id) ON DELETE CASCADE,
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,

    -- Type d'événement
    event_type VARCHAR(50) NOT NULL,                         -- CREATED, UPDATED, REGULARIZATION, LOCKED
    event_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Anciennes valeurs (pour UPDATE)
    old_prorata_rate NUMERIC(5, 4),
    old_taxable_turnover NUMERIC(20, 2),
    old_exempt_turnover NUMERIC(20, 2),

    -- Nouvelles valeurs
    new_prorata_rate NUMERIC(5, 4),
    new_taxable_turnover NUMERIC(20, 2),
    new_exempt_turnover NUMERIC(20, 2),

    -- Impact financier de la régularisation
    regularization_amount NUMERIC(20, 2),                    -- Montant de la régularisation
    regularization_reason TEXT,

    -- Auteur
    performed_by VARCHAR(100),
    notes TEXT,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Index
CREATE INDEX idx_vat_prorata_history_prorata ON vat_prorata_history(prorata_id);
CREATE INDEX idx_vat_prorata_history_company ON vat_prorata_history(company_id);
CREATE INDEX idx_vat_prorata_history_event ON vat_prorata_history(event_type);

-- ============================================
-- COMMENTS SQL (Documentation)
-- ============================================

COMMENT ON TABLE vat_prorata IS 'Prorata de TVA par année fiscale pour entreprises avec activités mixtes (taxables + exonérées) - Conforme CGI Cameroun Art. 133';

COMMENT ON COLUMN vat_prorata.company_id IS 'Entreprise concernée (isolation multi-tenant)';
COMMENT ON COLUMN vat_prorata.fiscal_year IS 'Année fiscale (ex: 2024)';
COMMENT ON COLUMN vat_prorata.taxable_turnover IS 'CA taxable = ventes soumises à TVA (comptes 70x avec TVA)';
COMMENT ON COLUMN vat_prorata.exempt_turnover IS 'CA exonéré = exports, hors champ TVA, exonérations';
COMMENT ON COLUMN vat_prorata.prorata_rate IS 'Prorata = (CA taxable ÷ CA total) - Valeur entre 0 et 1 (ex: 0.80 = 80%)';
COMMENT ON COLUMN vat_prorata.prorata_type IS 'PROVISIONAL (basé sur N-1) ou DEFINITIVE (CA réel de l''année)';
COMMENT ON COLUMN vat_prorata.is_locked IS 'Verrouillé après clôture fiscale - Empêche modifications';

COMMENT ON TABLE vat_recovery_calculation IS 'Calculs détaillés de TVA récupérable avec traçabilité complète (nature + prorata)';

COMMENT ON COLUMN vat_recovery_calculation.recovery_by_nature_rate IS 'Taux de récup. par nature: 1.0 (100%), 0.8 (80%), 0.0 (non récup.)';
COMMENT ON COLUMN vat_recovery_calculation.recoverable_by_nature IS 'TVA récup. AVANT prorata (basé uniquement sur nature dépense)';
COMMENT ON COLUMN vat_recovery_calculation.recoverable_with_prorata IS 'TVA récup. APRÈS prorata (si activités mixtes)';
COMMENT ON COLUMN vat_recovery_calculation.recoverable_vat IS 'TVA récupérable FINALE = min(by_nature, with_prorata)';
COMMENT ON COLUMN vat_recovery_calculation.non_recoverable_vat IS 'TVA non récupérable → passe en charge (606) ou incorporée à l''immo';

COMMENT ON TABLE vat_prorata_history IS 'Historique des modifications et régularisations du prorata (audit trail complet)';

-- ============================================
-- FONCTIONS UTILITAIRES
-- ============================================

-- Fonction pour calculer automatiquement le prorata_rate lors d'INSERT/UPDATE
CREATE OR REPLACE FUNCTION calculate_prorata_rate()
RETURNS TRIGGER AS $$
BEGIN
    -- Si total_turnover > 0, calculer le prorata
    IF NEW.total_turnover > 0 THEN
        NEW.prorata_rate := ROUND(NEW.taxable_turnover / NEW.total_turnover, 4);
    ELSE
        -- Si pas de CA, prorata = 100% par défaut
        NEW.prorata_rate := 1.0000;
    END IF;

    -- Calculer total_turnover si NULL
    IF NEW.total_turnover IS NULL OR NEW.total_turnover = 0 THEN
        NEW.total_turnover := NEW.taxable_turnover + NEW.exempt_turnover;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour auto-calcul du prorata
CREATE TRIGGER trigger_calculate_prorata_rate
BEFORE INSERT OR UPDATE ON vat_prorata
FOR EACH ROW
EXECUTE FUNCTION calculate_prorata_rate();

-- Fonction pour tracer l'historique des modifications
CREATE OR REPLACE FUNCTION track_prorata_history()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO vat_prorata_history (
            prorata_id, company_id, event_type,
            new_prorata_rate, new_taxable_turnover, new_exempt_turnover,
            performed_by
        ) VALUES (
            NEW.id, NEW.company_id, 'CREATED',
            NEW.prorata_rate, NEW.taxable_turnover, NEW.exempt_turnover,
            NEW.created_by
        );
    ELSIF TG_OP = 'UPDATE' THEN
        -- Si le prorata a changé, enregistrer
        IF OLD.prorata_rate != NEW.prorata_rate OR
           OLD.taxable_turnover != NEW.taxable_turnover OR
           OLD.exempt_turnover != NEW.exempt_turnover THEN
            INSERT INTO vat_prorata_history (
                prorata_id, company_id, event_type,
                old_prorata_rate, old_taxable_turnover, old_exempt_turnover,
                new_prorata_rate, new_taxable_turnover, new_exempt_turnover,
                performed_by
            ) VALUES (
                NEW.id, NEW.company_id, 'UPDATED',
                OLD.prorata_rate, OLD.taxable_turnover, OLD.exempt_turnover,
                NEW.prorata_rate, NEW.taxable_turnover, NEW.exempt_turnover,
                NEW.updated_by
            );
        END IF;

        -- Si verrouillé, enregistrer
        IF OLD.is_locked = FALSE AND NEW.is_locked = TRUE THEN
            INSERT INTO vat_prorata_history (
                prorata_id, company_id, event_type,
                new_prorata_rate, performed_by
            ) VALUES (
                NEW.id, NEW.company_id, 'LOCKED',
                NEW.prorata_rate, NEW.locked_by
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour historique
CREATE TRIGGER trigger_track_prorata_history
AFTER INSERT OR UPDATE ON vat_prorata
FOR EACH ROW
EXECUTE FUNCTION track_prorata_history();

-- ============================================
-- DONNÉES INITIALES (Exemple pour tests)
-- ============================================

-- Note: Les prorata réels seront créés par l'application
-- Ici on crée juste un exemple pour la company_id=1 si elle existe

-- Prorata provisoire 2024 pour company_id=1 (exemple: 85% taxable)
INSERT INTO vat_prorata (
    company_id, fiscal_year,
    taxable_turnover, exempt_turnover, total_turnover,
    prorata_type, is_active,
    notes, created_by
)
SELECT
    1, 2024,
    850000000, 150000000, 1000000000,
    'PROVISIONAL', TRUE,
    'Prorata provisoire 2024 basé sur exercice 2023 - À régulariser en fin d''année',
    'SYSTEM'
WHERE EXISTS (SELECT 1 FROM companies WHERE id = 1)
ON CONFLICT (company_id, fiscal_year, is_active) DO NOTHING;

-- ============================================
-- VUES UTILITAIRES
-- ============================================

-- Vue: Prorata actifs par entreprise
CREATE OR REPLACE VIEW v_active_prorata AS
SELECT
    p.id,
    p.company_id,
    c.name AS company_name,
    p.fiscal_year,
    p.taxable_turnover,
    p.exempt_turnover,
    p.total_turnover,
    p.prorata_rate,
    ROUND(p.prorata_rate * 100, 2) AS prorata_percentage,
    p.prorata_type,
    p.is_locked,
    p.calculation_date
FROM vat_prorata p
INNER JOIN companies c ON p.company_id = c.id
WHERE p.is_active = TRUE
ORDER BY p.fiscal_year DESC;

COMMENT ON VIEW v_active_prorata IS 'Prorata de TVA actifs par entreprise avec pourcentage calculé';

-- Vue: Statistiques de récupération par entreprise/année
CREATE OR REPLACE VIEW v_vat_recovery_stats AS
SELECT
    vrc.company_id,
    c.name AS company_name,
    vrc.fiscal_year,
    COUNT(*) AS total_calculations,
    SUM(vrc.vat_amount) AS total_vat,
    SUM(vrc.recoverable_vat) AS total_recoverable,
    SUM(vrc.non_recoverable_vat) AS total_non_recoverable,
    ROUND(SUM(vrc.recoverable_vat) / NULLIF(SUM(vrc.vat_amount), 0) * 100, 2) AS recovery_rate_percentage,
    COUNT(DISTINCT vrc.prorata_id) AS prorata_applications
FROM vat_recovery_calculation vrc
INNER JOIN companies c ON vrc.company_id = c.id
GROUP BY vrc.company_id, c.name, vrc.fiscal_year
ORDER BY vrc.fiscal_year DESC, c.name;

COMMENT ON VIEW v_vat_recovery_stats IS 'Statistiques de récupération de TVA par entreprise et année fiscale';

-- ============================================
-- FIN DE LA MIGRATION
-- ============================================
