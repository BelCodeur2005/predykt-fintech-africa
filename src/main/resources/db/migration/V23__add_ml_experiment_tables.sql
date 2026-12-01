-- =====================================================
-- Migration V10: ML Experiment Tracking Tables
-- =====================================================
-- Ajout des tables pour le tracking d'expériences ML
-- (MLExperiment et MLExperimentRun)
--
-- Date: 2025-12-18
-- Author: PREDYKT ML Team
-- =====================================================

-- =====================================================
-- Table: ml_experiments
-- =====================================================
CREATE TABLE ml_experiments (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT REFERENCES companies(id) ON DELETE CASCADE,

    -- Identification
    experiment_name VARCHAR(200) NOT NULL,
    description TEXT,
    experiment_type VARCHAR(50),

    -- Statut
    status VARCHAR(20) NOT NULL DEFAULT 'RUNNING',

    -- Méta-information
    tags JSONB,
    base_config JSONB,

    -- Timing
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    duration_seconds INTEGER,

    -- Meilleur run
    best_run_id BIGINT,
    best_accuracy DECIMAL(5, 4),

    -- Modèle déployé
    deployed_model_id BIGINT REFERENCES ml_models(id) ON DELETE SET NULL,

    -- Utilisateur
    created_by_user_id BIGINT REFERENCES users(id) ON DELETE SET NULL,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version INTEGER DEFAULT 0,

    CONSTRAINT chk_ml_experiments_status CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED', 'CANCELLED'))
);

-- Index pour ml_experiments
CREATE INDEX idx_ml_experiments_company ON ml_experiments(company_id);
CREATE INDEX idx_ml_experiments_status ON ml_experiments(status);
CREATE INDEX idx_ml_experiments_created ON ml_experiments(created_at);
CREATE INDEX idx_ml_experiments_type ON ml_experiments(experiment_type);

-- =====================================================
-- Table: ml_experiment_runs
-- =====================================================
CREATE TABLE ml_experiment_runs (
    id BIGSERIAL PRIMARY KEY,
    experiment_id BIGINT NOT NULL REFERENCES ml_experiments(id) ON DELETE CASCADE,

    -- Identification
    run_number INTEGER NOT NULL,
    run_name VARCHAR(200),

    -- Hyperparamètres
    hyperparameters JSONB NOT NULL,

    -- Métriques de performance
    accuracy DECIMAL(5, 4),
    precision_score DECIMAL(5, 4),
    recall_score DECIMAL(5, 4),
    f1_score DECIMAL(5, 4),
    roc_auc DECIMAL(5, 4),

    -- Métriques additionnelles
    metrics JSONB,

    -- Statut
    status VARCHAR(20) NOT NULL DEFAULT 'RUNNING',
    error_message TEXT,

    -- Timing
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    duration_seconds INTEGER,

    -- Données entraînement
    training_samples INTEGER,
    validation_samples INTEGER,
    test_samples INTEGER,

    -- Tags et notes
    tags JSONB,
    notes TEXT,

    -- Artefacts
    model_path TEXT,
    log_file_path TEXT,

    -- Modèle déployé
    deployed_as_model_id BIGINT REFERENCES ml_models(id) ON DELETE SET NULL,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(100),
    updated_at TIMESTAMP,
    updated_by VARCHAR(100),
    version INTEGER DEFAULT 0,

    CONSTRAINT uk_ml_experiment_run_number UNIQUE (experiment_id, run_number),
    CONSTRAINT chk_ml_experiment_runs_status CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED', 'TIMEOUT'))
);

-- Index pour ml_experiment_runs
CREATE INDEX idx_ml_experiment_runs_exp ON ml_experiment_runs(experiment_id);
CREATE INDEX idx_ml_experiment_runs_status ON ml_experiment_runs(status);
CREATE INDEX idx_ml_experiment_runs_accuracy ON ml_experiment_runs(accuracy);
CREATE INDEX idx_ml_experiment_runs_f1 ON ml_experiment_runs(f1_score);

-- =====================================================
-- Contrainte de clé étrangère pour best_run_id
-- =====================================================
-- Ajoutée après création des deux tables pour éviter la dépendance circulaire
ALTER TABLE ml_experiments
    ADD CONSTRAINT fk_ml_experiments_best_run
    FOREIGN KEY (best_run_id) REFERENCES ml_experiment_runs(id) ON DELETE SET NULL;

-- =====================================================
-- Commentaires sur les tables
-- =====================================================
COMMENT ON TABLE ml_experiments IS 'Table de tracking des expériences ML (grid search, hyperparameter tuning, etc.)';
COMMENT ON TABLE ml_experiment_runs IS 'Table des runs individuels d''une expérience ML';

COMMENT ON COLUMN ml_experiments.experiment_name IS 'Nom de l''expérience (ex: "Grid Search XGBoost")';
COMMENT ON COLUMN ml_experiments.experiment_type IS 'Type: GRID_SEARCH, RANDOM_SEARCH, BAYESIAN_OPTIMIZATION, MANUAL, AB_TEST';
COMMENT ON COLUMN ml_experiments.base_config IS 'Configuration de base commune à tous les runs';
COMMENT ON COLUMN ml_experiments.best_run_id IS 'Référence vers le meilleur run de l''expérience';

COMMENT ON COLUMN ml_experiment_runs.run_number IS 'Numéro séquentiel du run dans l''expérience (1, 2, 3...)';
COMMENT ON COLUMN ml_experiment_runs.hyperparameters IS 'Hyperparamètres testés dans ce run (JSON)';
COMMENT ON COLUMN ml_experiment_runs.metrics IS 'Métriques additionnelles custom (confusion matrix, feature importance, etc.)';
