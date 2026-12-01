-- ============================================================================
-- Migration V16: Système de Machine Learning pour Matching Bancaire
-- ============================================================================
-- Description: Ajoute les tables nécessaires pour l'apprentissage automatique
--              du système de rapprochement bancaire intelligent
-- Author: PREDYKT ML Team
-- Date: 2025-01-07
-- ============================================================================

-- ===========================================================================
-- 1. TABLE: ml_training_data
-- ===========================================================================
-- Stocke l'historique complet des décisions utilisateur pour entraînement ML
-- Chaque validation (APPLIED/REJECTED) devient une donnée d'apprentissage

CREATE TABLE ml_training_data (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    suggestion_id BIGINT REFERENCES bank_reconciliation_suggestions(id) ON DELETE SET NULL,

    -- Transaction bancaire et écriture comptable matchées
    bank_transaction_id BIGINT REFERENCES bank_transactions(id) ON DELETE SET NULL,
    gl_entry_id BIGINT REFERENCES general_ledger(id) ON DELETE SET NULL,

    -- Label d'apprentissage (TRUE = bon match, FALSE = mauvais match)
    was_accepted BOOLEAN NOT NULL,
    user_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
    rejection_reason TEXT,

    -- Features au moment de la prédiction (JSON)
    features JSONB NOT NULL,

    -- Métadonnées ML
    model_version VARCHAR(20),
    prediction_confidence DECIMAL(5,2),  -- Confiance du modèle à ce moment

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Contraintes
    CONSTRAINT chk_confidence CHECK (prediction_confidence >= 0 AND prediction_confidence <= 100)
);

-- Index pour requêtes d'entraînement
CREATE INDEX idx_ml_training_company ON ml_training_data(company_id);
CREATE INDEX idx_ml_training_suggestion ON ml_training_data(suggestion_id);
CREATE INDEX idx_ml_training_accepted ON ml_training_data(was_accepted);
CREATE INDEX idx_ml_training_created ON ml_training_data(created_at DESC);

-- Index pour analyse par modèle
CREATE INDEX idx_ml_training_model_version ON ml_training_data(model_version);

-- Index JSONB pour recherches sur features
CREATE INDEX idx_ml_training_features ON ml_training_data USING GIN(features);

COMMENT ON TABLE ml_training_data IS 'Historique des validations utilisateur pour entraînement Machine Learning';
COMMENT ON COLUMN ml_training_data.features IS 'Features extraites au moment de la prédiction (JSON): amount_diff, date_diff, text_similarity, etc.';
COMMENT ON COLUMN ml_training_data.was_accepted IS 'TRUE si suggestion acceptée (APPLIED), FALSE si rejetée (REJECTED)';

-- ===========================================================================
-- 2. TABLE: ml_models
-- ===========================================================================
-- Registry des modèles ML entraînés et déployés

CREATE TABLE ml_models (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT REFERENCES companies(id) ON DELETE CASCADE,

    -- Identifiant et version
    model_name VARCHAR(100) NOT NULL,
    model_version VARCHAR(20) NOT NULL,

    -- Type de modèle
    algorithm VARCHAR(50) NOT NULL, -- RANDOM_FOREST, XGBOOST, NEURAL_NETWORK, etc.

    -- Métriques de performance
    accuracy DECIMAL(5,4),      -- Précision globale (0-1)
    precision_score DECIMAL(5,4),
    recall_score DECIMAL(5,4),
    f1_score DECIMAL(5,4),
    roc_auc DECIMAL(5,4),

    -- Données d'entraînement
    training_samples_count INT,
    training_start_date TIMESTAMP,
    training_end_date TIMESTAMP,
    training_duration_seconds INT,

    -- Features utilisées
    features_list JSONB,  -- Liste des features avec importance

    -- Statut et déploiement
    status VARCHAR(20) NOT NULL DEFAULT 'TRAINING',
    -- TRAINING, TRAINED, DEPLOYED, DEPRECATED
    is_active BOOLEAN DEFAULT FALSE,
    deployed_at TIMESTAMP,
    deprecated_at TIMESTAMP,

    -- Configuration hyperparamètres
    hyperparameters JSONB,

    -- Modèle sérialisé (optionnel, peut être sur S3/filesystem)
    model_path TEXT,

    -- Audit
    created_by BIGINT REFERENCES users(id),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Contraintes
    CONSTRAINT uk_ml_model_version UNIQUE (company_id, model_name, model_version),
    CONSTRAINT chk_ml_accuracy CHECK (accuracy IS NULL OR (accuracy >= 0 AND accuracy <= 1)),
    CONSTRAINT chk_ml_status CHECK (status IN ('TRAINING', 'TRAINED', 'DEPLOYED', 'DEPRECATED'))
);

CREATE INDEX idx_ml_models_company ON ml_models(company_id);
CREATE INDEX idx_ml_models_active ON ml_models(is_active) WHERE is_active = TRUE;
CREATE INDEX idx_ml_models_status ON ml_models(status);

COMMENT ON TABLE ml_models IS 'Registry des modèles ML entraînés (versioning, métriques, déploiement)';
COMMENT ON COLUMN ml_models.is_active IS 'TRUE si ce modèle est utilisé en production pour les prédictions';

-- ===========================================================================
-- 3. TABLE: ml_predictions_log
-- ===========================================================================
-- Log de toutes les prédictions ML pour monitoring et debugging

CREATE TABLE ml_predictions_log (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    model_id BIGINT REFERENCES ml_models(id) ON DELETE SET NULL,

    -- Contexte de prédiction
    reconciliation_id BIGINT REFERENCES bank_reconciliations(id) ON DELETE CASCADE,
    bank_transaction_id BIGINT NOT NULL REFERENCES bank_transactions(id) ON DELETE CASCADE,
    gl_entry_id BIGINT NOT NULL REFERENCES general_ledger(id) ON DELETE CASCADE,

    -- Résultat de prédiction
    predicted_match BOOLEAN NOT NULL,  -- TRUE si modèle prédit un match
    confidence_score DECIMAL(5,2) NOT NULL,

    -- Features utilisées
    features JSONB NOT NULL,

    -- Métadonnées
    prediction_time_ms INT,  -- Temps de calcul en millisecondes

    -- Résultat final (si déjà validé)
    actual_outcome BOOLEAN,  -- NULL si pas encore validé
    was_correct BOOLEAN,     -- TRUE si prédiction = outcome

    -- Audit
    predicted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_ml_pred_confidence CHECK (confidence_score >= 0 AND confidence_score <= 100)
);

CREATE INDEX idx_ml_predictions_company ON ml_predictions_log(company_id);
CREATE INDEX idx_ml_predictions_model ON ml_predictions_log(model_id);
CREATE INDEX idx_ml_predictions_reconciliation ON ml_predictions_log(reconciliation_id);
CREATE INDEX idx_ml_predictions_date ON ml_predictions_log(predicted_at DESC);

-- Index pour analyse de performance du modèle
CREATE INDEX idx_ml_predictions_correctness ON ml_predictions_log(was_correct) WHERE was_correct IS NOT NULL;

COMMENT ON TABLE ml_predictions_log IS 'Log de toutes les prédictions ML pour monitoring et amélioration continue';
COMMENT ON COLUMN ml_predictions_log.was_correct IS 'TRUE si prédiction = résultat final (calculé après validation utilisateur)';

-- ===========================================================================
-- 4. TABLE: ml_feature_importance
-- ===========================================================================
-- Importance des features par modèle (pour explainability)

CREATE TABLE ml_feature_importance (
    id BIGSERIAL PRIMARY KEY,
    model_id BIGINT NOT NULL REFERENCES ml_models(id) ON DELETE CASCADE,

    feature_name VARCHAR(100) NOT NULL,
    importance_score DECIMAL(8,6) NOT NULL,  -- 0-1
    rank INT,  -- Classement par importance

    -- Statistiques de la feature
    mean_value DECIMAL(15,4),
    std_dev DECIMAL(15,4),
    min_value DECIMAL(15,4),
    max_value DECIMAL(15,4),

    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uk_ml_feature_model UNIQUE (model_id, feature_name)
);

CREATE INDEX idx_ml_feature_model ON ml_feature_importance(model_id);
CREATE INDEX idx_ml_feature_importance ON ml_feature_importance(importance_score DESC);

COMMENT ON TABLE ml_feature_importance IS 'Importance des features pour explainability (SHAP, feature importance)';

-- ===========================================================================
-- 5. TABLE: ml_monitoring_metrics
-- ===========================================================================
-- Métriques de monitoring en temps réel (drift detection, performance)

CREATE TABLE ml_monitoring_metrics (
    id BIGSERIAL PRIMARY KEY,
    company_id BIGINT NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    model_id BIGINT REFERENCES ml_models(id) ON DELETE SET NULL,

    -- Période de calcul
    metric_date DATE NOT NULL,
    metric_hour INT,  -- 0-23 pour métriques horaires

    -- Métriques de performance
    total_predictions INT DEFAULT 0,
    correct_predictions INT DEFAULT 0,
    false_positives INT DEFAULT 0,
    false_negatives INT DEFAULT 0,

    current_accuracy DECIMAL(5,4),
    current_precision DECIMAL(5,4),
    current_recall DECIMAL(5,4),

    -- Drift detection
    data_drift_score DECIMAL(5,4),  -- Score de dérive des données
    concept_drift_detected BOOLEAN DEFAULT FALSE,

    -- Performance technique
    avg_prediction_time_ms DECIMAL(10,2),
    max_prediction_time_ms INT,

    -- Audit
    calculated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uk_ml_monitoring_date UNIQUE (company_id, model_id, metric_date, metric_hour)
);

CREATE INDEX idx_ml_monitoring_company ON ml_monitoring_metrics(company_id);
CREATE INDEX idx_ml_monitoring_model ON ml_monitoring_metrics(model_id);
CREATE INDEX idx_ml_monitoring_date ON ml_monitoring_metrics(metric_date DESC);
CREATE INDEX idx_ml_monitoring_drift ON ml_monitoring_metrics(concept_drift_detected) WHERE concept_drift_detected = TRUE;

COMMENT ON TABLE ml_monitoring_metrics IS 'Métriques de monitoring ML (performance, drift detection, alertes)';
COMMENT ON COLUMN ml_monitoring_metrics.data_drift_score IS 'Score de dérive des données (0=stable, 1=dérive totale)';

-- ===========================================================================
-- 6. Altération de bank_reconciliation_suggestions
-- ===========================================================================
-- Ajouter colonnes ML à la table existante

-- Ajout de colonnes pour traçabilité ML
ALTER TABLE bank_reconciliation_suggestions
    ADD COLUMN IF NOT EXISTS ml_model_id BIGINT REFERENCES ml_models(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS ml_prediction_id BIGINT REFERENCES ml_predictions_log(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS ml_features JSONB;

-- Index pour requêtes ML
CREATE INDEX IF NOT EXISTS idx_suggestions_ml_model ON bank_reconciliation_suggestions(ml_model_id);

COMMENT ON COLUMN bank_reconciliation_suggestions.ml_model_id IS 'Modèle ML ayant généré cette suggestion';
COMMENT ON COLUMN bank_reconciliation_suggestions.ml_prediction_id IS 'Lien vers le log de prédiction ML';
COMMENT ON COLUMN bank_reconciliation_suggestions.ml_features IS 'Features ML utilisées pour cette prédiction (cache pour explainability)';

-- ===========================================================================
-- 7. Vues d'analyse ML
-- ===========================================================================

-- Vue: Performance globale des modèles
CREATE OR REPLACE VIEW v_ml_model_performance AS
SELECT
    m.id,
    m.company_id,
    c.name as company_name,
    m.model_name,
    m.model_version,
    m.algorithm,
    m.accuracy,
    m.precision_score,
    m.recall_score,
    m.f1_score,
    m.training_samples_count,
    m.is_active,
    m.status,
    COUNT(p.id) as total_predictions,
    SUM(CASE WHEN p.was_correct = TRUE THEN 1 ELSE 0 END) as correct_predictions,
    CASE
        WHEN COUNT(p.id) > 0 THEN
            ROUND(SUM(CASE WHEN p.was_correct = TRUE THEN 1 ELSE 0 END)::DECIMAL / COUNT(p.id), 4)
        ELSE NULL
    END as real_world_accuracy,
    m.deployed_at,
    MAX(p.predicted_at) as last_prediction_at
FROM ml_models m
JOIN companies c ON c.id = m.company_id
LEFT JOIN ml_predictions_log p ON p.model_id = m.id AND p.was_correct IS NOT NULL
GROUP BY m.id, c.name;

COMMENT ON VIEW v_ml_model_performance IS 'Vue consolidée de la performance des modèles ML';

-- Vue: Monitoring quotidien
CREATE OR REPLACE VIEW v_ml_daily_monitoring AS
SELECT
    mm.company_id,
    c.name as company_name,
    mm.model_id,
    m.model_name,
    m.model_version,
    mm.metric_date,
    SUM(mm.total_predictions) as total_predictions,
    SUM(mm.correct_predictions) as correct_predictions,
    CASE
        WHEN SUM(mm.total_predictions) > 0 THEN
            ROUND(SUM(mm.correct_predictions)::DECIMAL / SUM(mm.total_predictions), 4)
        ELSE NULL
    END as daily_accuracy,
    MAX(mm.data_drift_score) as max_drift_score,
    BOOL_OR(mm.concept_drift_detected) as drift_detected,
    ROUND(AVG(mm.avg_prediction_time_ms), 2) as avg_latency_ms
FROM ml_monitoring_metrics mm
JOIN companies c ON c.id = mm.company_id
LEFT JOIN ml_models m ON m.id = mm.model_id
GROUP BY mm.company_id, c.name, mm.model_id, m.model_name, m.model_version, mm.metric_date;

COMMENT ON VIEW v_ml_daily_monitoring IS 'Monitoring quotidien des modèles ML (accuracy, drift, latence)';

-- ===========================================================================
-- 8. Fonctions utilitaires
-- ===========================================================================

-- Fonction: Marquer une prédiction comme correcte/incorrecte
CREATE OR REPLACE FUNCTION ml_update_prediction_outcome(
    p_prediction_id BIGINT,
    p_actual_outcome BOOLEAN
) RETURNS VOID AS $$
BEGIN
    UPDATE ml_predictions_log
    SET actual_outcome = p_actual_outcome,
        was_correct = (predicted_match = p_actual_outcome)
    WHERE id = p_prediction_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION ml_update_prediction_outcome IS 'Met à jour le résultat réel d''une prédiction après validation utilisateur';

-- Fonction: Récupérer les données d'entraînement pour un modèle
CREATE OR REPLACE FUNCTION ml_get_training_data(
    p_company_id BIGINT,
    p_min_samples INT DEFAULT 100
) RETURNS TABLE (
    id BIGINT,
    features JSONB,
    label BOOLEAN,
    created_at TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        t.id,
        t.features,
        t.was_accepted as label,
        t.created_at
    FROM ml_training_data t
    WHERE t.company_id = p_company_id
    ORDER BY t.created_at DESC
    LIMIT GREATEST(p_min_samples, 10000);  -- Max 10k samples
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION ml_get_training_data IS 'Récupère les données d''entraînement pour un modèle (features + labels)';

-- ===========================================================================
-- 9. Trigger: Auto-enregistrement des décisions comme training data
-- ===========================================================================

CREATE OR REPLACE FUNCTION trg_record_ml_training_data()
RETURNS TRIGGER AS $$
BEGIN
    -- Enregistrer uniquement si statut = APPLIED ou REJECTED
    IF NEW.status IN ('APPLIED', 'REJECTED') AND
       OLD.status = 'PENDING' THEN

        INSERT INTO ml_training_data (
            company_id,
            suggestion_id,
            bank_transaction_id,
            gl_entry_id,
            was_accepted,
            user_id,
            rejection_reason,
            features,
            model_version,
            prediction_confidence
        )
        SELECT
            r.company_id,
            NEW.id,
            (SELECT bank_transaction_id FROM suggestion_bank_transactions WHERE suggestion_id = NEW.id LIMIT 1),
            (SELECT gl_entry_id FROM suggestion_gl_entries WHERE suggestion_id = NEW.id LIMIT 1),
            (NEW.status = 'APPLIED'),
            NULL,  -- user_id à implémenter
            CASE WHEN NEW.status = 'REJECTED' THEN NEW.matching_reason ELSE NULL END,
            COALESCE(NEW.ml_features, NEW.metadata::JSONB, '{}'::JSONB),
            (SELECT model_version FROM ml_models WHERE id = NEW.ml_model_id),
            NEW.confidence_score
        FROM bank_reconciliations r
        WHERE r.id = NEW.reconciliation_id;

        -- Mettre à jour l'outcome de la prédiction
        IF NEW.ml_prediction_id IS NOT NULL THEN
            PERFORM ml_update_prediction_outcome(
                NEW.ml_prediction_id,
                (NEW.status = 'APPLIED')
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Créer le trigger
DROP TRIGGER IF EXISTS trg_auto_ml_training ON bank_reconciliation_suggestions;
CREATE TRIGGER trg_auto_ml_training
    AFTER UPDATE ON bank_reconciliation_suggestions
    FOR EACH ROW
    EXECUTE FUNCTION trg_record_ml_training_data();

COMMENT ON FUNCTION trg_record_ml_training_data IS 'Trigger: Enregistre automatiquement les validations comme données d''apprentissage ML';

-- ===========================================================================
-- 10. Données initiales
-- ===========================================================================

-- Insérer un modèle "baseline" (règles actuelles)
INSERT INTO ml_models (
    company_id,
    model_name,
    model_version,
    algorithm,
    accuracy,
    training_samples_count,
    status,
    is_active,
    features_list,
    hyperparameters
)
SELECT
    id as company_id,
    'rule_based_baseline' as model_name,
    'v1.0' as model_version,
    'RULE_BASED' as algorithm,
    0.85 as accuracy,
    0 as training_samples_count,
    'DEPLOYED' as status,
    TRUE as is_active,
    '["amount_similarity", "date_diff", "text_similarity", "reference_match"]'::JSONB as features_list,
    '{"type": "rules", "exact_match_score": 100, "good_match_score": 90}'::JSONB as hyperparameters
FROM companies
WHERE NOT EXISTS (
    SELECT 1 FROM ml_models WHERE model_name = 'rule_based_baseline'
);

-- ===========================================================================
-- FIN Migration V16
-- ===========================================================================
