-- ================================================
-- V5: Relations CABINET et Authentification avancée
-- ================================================

-- ========== MISE À JOUR DE LA TABLE USERS ==========
-- Ajout de la relation avec Cabinet et autres champs manquants
ALTER TABLE users ADD COLUMN IF NOT EXISTS cabinet_id BIGINT;
ALTER TABLE users ADD CONSTRAINT fk_users_cabinet FOREIGN KEY (cabinet_id) REFERENCES cabinets(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS idx_users_cabinet ON users(cabinet_id);

-- ========== MISE À JOUR DE LA TABLE ROLES ==========
-- Ajout des champs manquants pour le système RBAC avancé
ALTER TABLE roles ADD COLUMN IF NOT EXISTS is_system BOOLEAN DEFAULT FALSE;
ALTER TABLE roles ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP;

-- ========== MISE À JOUR DE LA TABLE PERMISSIONS ==========
-- Ajout des champs manquants pour permissions granulaires
ALTER TABLE permissions DROP COLUMN IF EXISTS code;
ALTER TABLE permissions DROP COLUMN IF EXISTS resource;

ALTER TABLE permissions ADD COLUMN IF NOT EXISTS permission_code VARCHAR(100) UNIQUE NOT NULL DEFAULT '';
ALTER TABLE permissions ADD COLUMN IF NOT EXISTS name VARCHAR(100) NOT NULL DEFAULT '';
ALTER TABLE permissions ADD COLUMN IF NOT EXISTS resource_type VARCHAR(50) NOT NULL DEFAULT '';
ALTER TABLE permissions ADD COLUMN IF NOT EXISTS is_system BOOLEAN DEFAULT FALSE;
ALTER TABLE permissions ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP;

-- Créer un index unique sur permission_code
CREATE UNIQUE INDEX IF NOT EXISTS idx_permissions_code ON permissions(permission_code);
CREATE INDEX IF NOT EXISTS idx_permissions_resource ON permissions(resource_type);

-- ========== TABLE USER_SESSIONS (si elle n'existe pas déjà) ==========
-- Remplacer la version simplifiée par la version complète
DROP TABLE IF EXISTS user_sessions CASCADE;

CREATE TABLE user_sessions (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    session_id VARCHAR(100) UNIQUE NOT NULL,
    ip_address VARCHAR(45),
    user_agent TEXT,
    device VARCHAR(100),
    location VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    last_activity_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    ended_at TIMESTAMP,
    end_reason VARCHAR(100),

    CONSTRAINT fk_user_sessions_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_user_sessions_user ON user_sessions(user_id);
CREATE INDEX idx_user_sessions_session_id ON user_sessions(session_id);
CREATE INDEX idx_user_sessions_active ON user_sessions(is_active);
CREATE INDEX idx_user_sessions_expires ON user_sessions(expires_at);

-- ========== TABLE JWT_TOKENS ==========
CREATE TABLE IF NOT EXISTS jwt_tokens (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    jti VARCHAR(36) UNIQUE NOT NULL,
    token_type VARCHAR(20) DEFAULT 'ACCESS' NOT NULL,
    is_revoked BOOLEAN DEFAULT FALSE NOT NULL,
    revoked_at TIMESTAMP,
    revoked_reason VARCHAR(200),
    issued_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    ip_address VARCHAR(45),
    user_agent TEXT,

    CONSTRAINT fk_jwt_tokens_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_jwt_tokens_user ON jwt_tokens(user_id);
CREATE UNIQUE INDEX idx_jwt_tokens_jti ON jwt_tokens(jti);
CREATE INDEX idx_jwt_tokens_revoked ON jwt_tokens(is_revoked);
CREATE INDEX idx_jwt_tokens_expires ON jwt_tokens(expires_at);

-- ========== TABLE USER_COMPANY_ACCESS ==========
CREATE TABLE IF NOT EXISTS user_company_access (
    user_id BIGINT NOT NULL,
    company_id BIGINT NOT NULL,
    access_level VARCHAR(20) DEFAULT 'READ_ONLY' NOT NULL,
    granted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    granted_by VARCHAR(100),

    PRIMARY KEY (user_id, company_id),
    CONSTRAINT fk_user_company_access_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_user_company_access_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT chk_access_level CHECK (access_level IN ('READ_ONLY', 'READ_WRITE', 'ADMIN'))
);

CREATE INDEX idx_user_company_access_user ON user_company_access(user_id);
CREATE INDEX idx_user_company_access_company ON user_company_access(company_id);
CREATE INDEX idx_user_company_access_level ON user_company_access(access_level);

-- ========== TABLE TIME_TRACKING ==========
CREATE TABLE IF NOT EXISTS time_tracking (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    company_id BIGINT NOT NULL,
    task_date DATE NOT NULL,
    duration_minutes INTEGER NOT NULL,
    task_description TEXT,
    task_type VARCHAR(50),
    is_billable BOOLEAN DEFAULT TRUE NOT NULL,
    hourly_rate DECIMAL(10, 2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by VARCHAR(100),

    CONSTRAINT fk_time_tracking_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_time_tracking_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
    CONSTRAINT chk_task_type CHECK (task_type IN ('SAISIE', 'REVISION', 'DECLARATION', 'CONSEIL', 'AUTRE'))
);

CREATE INDEX idx_time_tracking_user ON time_tracking(user_id);
CREATE INDEX idx_time_tracking_company ON time_tracking(company_id);
CREATE INDEX idx_time_tracking_date ON time_tracking(task_date);
CREATE INDEX idx_time_tracking_billable ON time_tracking(is_billable);

-- ========== TABLE CABINET_INVOICES ==========
CREATE TABLE IF NOT EXISTS cabinet_invoices (
    id BIGSERIAL PRIMARY KEY,
    cabinet_id BIGINT NOT NULL,
    invoice_number VARCHAR(50) UNIQUE NOT NULL,
    invoice_date DATE NOT NULL,
    due_date DATE NOT NULL,
    amount_ht DECIMAL(15, 2) NOT NULL,
    vat_amount DECIMAL(15, 2) DEFAULT 0 NOT NULL,
    amount_ttc DECIMAL(15, 2) NOT NULL,
    status VARCHAR(20) DEFAULT 'PENDING' NOT NULL,
    paid_at TIMESTAMP,
    payment_method VARCHAR(50),
    period_start DATE,
    period_end DATE,
    description TEXT,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMP,
    created_by VARCHAR(100),
    updated_by VARCHAR(100),
    version INTEGER DEFAULT 0,

    CONSTRAINT fk_cabinet_invoices_cabinet FOREIGN KEY (cabinet_id) REFERENCES cabinets(id) ON DELETE CASCADE,
    CONSTRAINT chk_invoice_status CHECK (status IN ('PENDING', 'PAID', 'OVERDUE', 'CANCELLED'))
);

CREATE INDEX idx_cabinet_invoices_cabinet ON cabinet_invoices(cabinet_id);
CREATE INDEX idx_cabinet_invoices_status ON cabinet_invoices(status);
CREATE INDEX idx_cabinet_invoices_date ON cabinet_invoices(invoice_date);
CREATE UNIQUE INDEX idx_cabinet_invoices_number ON cabinet_invoices(invoice_number);

-- ========== MISE À JOUR DE TENANT_METADATA ==========
-- Ajouter les colonnes manquantes si elles n'existent pas
ALTER TABLE tenant_metadata ADD COLUMN IF NOT EXISTS display_name VARCHAR(200);
ALTER TABLE tenant_metadata ADD COLUMN IF NOT EXISTS subdomain VARCHAR(100);
ALTER TABLE tenant_metadata ADD COLUMN IF NOT EXISTS custom_domain VARCHAR(200);
ALTER TABLE tenant_metadata ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE NOT NULL;
ALTER TABLE tenant_metadata ADD COLUMN IF NOT EXISTS settings JSONB;

-- Créer les index
CREATE INDEX IF NOT EXISTS idx_tenant_metadata_mode ON tenant_metadata(tenant_mode);
CREATE INDEX IF NOT EXISTS idx_tenant_metadata_active ON tenant_metadata(is_active);
CREATE INDEX IF NOT EXISTS idx_tenant_metadata_subdomain ON tenant_metadata(subdomain);
CREATE INDEX IF NOT EXISTS idx_tenant_metadata_custom_domain ON tenant_metadata(custom_domain);

-- ========== COMMENTAIRES ==========
COMMENT ON TABLE user_sessions IS 'Sessions utilisateurs actives pour tracking et sécurité';
COMMENT ON TABLE jwt_tokens IS 'Tokens JWT pour gestion de révocation et audit';
COMMENT ON TABLE user_company_access IS 'Accès des utilisateurs aux dossiers clients (MODE CABINET)';
COMMENT ON TABLE time_tracking IS 'Suivi du temps passé sur les dossiers clients (MODE CABINET)';
COMMENT ON TABLE cabinet_invoices IS 'Factures émises par les cabinets comptables (MODE CABINET)';

COMMENT ON COLUMN users.cabinet_id IS 'Cabinet auquel appartient l utilisateur (MODE CABINET uniquement)';
COMMENT ON COLUMN roles.is_system IS 'Indique si le rôle est un rôle système (non modifiable)';
COMMENT ON COLUMN permissions.permission_code IS 'Code unique de la permission (format: RESOURCE:ACTION)';
COMMENT ON COLUMN permissions.is_system IS 'Indique si la permission est système (non modifiable)';
