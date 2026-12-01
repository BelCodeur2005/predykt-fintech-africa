-- Migration: Ajouter colonne validated_at à ml_predictions_log
-- Description: Ajout du timestamp de validation pour feedback loop ML
-- Date: 2025-12-18

-- Ajouter la colonne validated_at
ALTER TABLE ml_predictions_log
ADD COLUMN validated_at TIMESTAMP;

-- Créer un index pour les requêtes de performance
CREATE INDEX idx_ml_predictions_validated ON ml_predictions_log(validated_at);

-- Commentaires
COMMENT ON COLUMN ml_predictions_log.validated_at IS 'Date et heure de validation du feedback utilisateur';
