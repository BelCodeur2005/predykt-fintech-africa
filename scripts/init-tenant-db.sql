-- ============================================
-- Script d'initialisation PostgreSQL
-- Base de données PREDYKT - Mode DEDICATED/CABINET
-- Utilisé par docker-compose-tenant-template.yml
-- ============================================

-- Création des extensions nécessaires
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

-- Configuration optimisée pour tenant dédié
ALTER SYSTEM SET shared_buffers = '256MB';
ALTER SYSTEM SET effective_cache_size = '1GB';
ALTER SYSTEM SET maintenance_work_mem = '64MB';
ALTER SYSTEM SET checkpoint_completion_target = 0.9;
ALTER SYSTEM SET wal_buffers = '16MB';
ALTER SYSTEM SET default_statistics_target = 100;
ALTER SYSTEM SET random_page_cost = 1.1;
ALTER SYSTEM SET effective_io_concurrency = 200;
ALTER SYSTEM SET work_mem = '2621kB';

-- Configuration pour le logging des requêtes lentes
ALTER SYSTEM SET log_min_duration_statement = 1000; -- 1 seconde
ALTER SYSTEM SET log_line_prefix = '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h ';

-- Message de confirmation
DO $$
BEGIN
    RAISE NOTICE '✓ Base de données tenant PREDYKT initialisée';
    RAISE NOTICE '✓ Mode: DEDICATED/CABINET';
    RAISE NOTICE '✓ Extensions PostgreSQL activées';
    RAISE NOTICE '✓ Flyway va maintenant appliquer les migrations...';
END $$;
