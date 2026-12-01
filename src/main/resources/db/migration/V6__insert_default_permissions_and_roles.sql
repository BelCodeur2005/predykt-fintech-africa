-- ================================================
-- V6: Données initiales - Permissions et Rôles système
-- ================================================

-- ========== PERMISSIONS SYSTÈME ==========

-- Permissions COMPANY (Entreprises)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('COMPANY:READ', 'Lire les entreprises', 'COMPANY', 'READ', 'Permet de consulter les informations des entreprises', TRUE, CURRENT_TIMESTAMP),
    ('COMPANY:CREATE', 'Créer des entreprises', 'COMPANY', 'CREATE', 'Permet de créer de nouvelles entreprises', TRUE, CURRENT_TIMESTAMP),
    ('COMPANY:UPDATE', 'Modifier des entreprises', 'COMPANY', 'UPDATE', 'Permet de modifier les entreprises existantes', TRUE, CURRENT_TIMESTAMP),
    ('COMPANY:DELETE', 'Supprimer des entreprises', 'COMPANY', 'DELETE', 'Permet de supprimer des entreprises', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions JOURNAL_ENTRY (Écritures comptables)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('JOURNAL_ENTRY:READ', 'Lire les écritures', 'JOURNAL_ENTRY', 'READ', 'Permet de consulter les écritures comptables', TRUE, CURRENT_TIMESTAMP),
    ('JOURNAL_ENTRY:CREATE', 'Créer des écritures', 'JOURNAL_ENTRY', 'CREATE', 'Permet de créer de nouvelles écritures comptables', TRUE, CURRENT_TIMESTAMP),
    ('JOURNAL_ENTRY:UPDATE', 'Modifier des écritures', 'JOURNAL_ENTRY', 'UPDATE', 'Permet de modifier les écritures comptables', TRUE, CURRENT_TIMESTAMP),
    ('JOURNAL_ENTRY:DELETE', 'Supprimer des écritures', 'JOURNAL_ENTRY', 'DELETE', 'Permet de supprimer des écritures comptables', TRUE, CURRENT_TIMESTAMP),
    ('JOURNAL_ENTRY:VALIDATE', 'Valider des écritures', 'JOURNAL_ENTRY', 'VALIDATE', 'Permet de valider les écritures comptables', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions CHART_OF_ACCOUNTS (Plan comptable)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('CHART_OF_ACCOUNTS:READ', 'Lire le plan comptable', 'CHART_OF_ACCOUNTS', 'READ', 'Permet de consulter le plan comptable', TRUE, CURRENT_TIMESTAMP),
    ('CHART_OF_ACCOUNTS:CREATE', 'Créer des comptes', 'CHART_OF_ACCOUNTS', 'CREATE', 'Permet de créer de nouveaux comptes comptables', TRUE, CURRENT_TIMESTAMP),
    ('CHART_OF_ACCOUNTS:UPDATE', 'Modifier des comptes', 'CHART_OF_ACCOUNTS', 'UPDATE', 'Permet de modifier les comptes comptables', TRUE, CURRENT_TIMESTAMP),
    ('CHART_OF_ACCOUNTS:DELETE', 'Supprimer des comptes', 'CHART_OF_ACCOUNTS', 'DELETE', 'Permet de supprimer des comptes comptables', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions REPORT (Rapports financiers)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('REPORT:READ', 'Consulter les rapports', 'REPORT', 'READ', 'Permet de consulter les rapports financiers', TRUE, CURRENT_TIMESTAMP),
    ('REPORT:EXPORT', 'Exporter les rapports', 'REPORT', 'EXPORT', 'Permet d exporter les rapports financiers', TRUE, CURRENT_TIMESTAMP),
    ('REPORT:CREATE', 'Créer des rapports', 'REPORT', 'CREATE', 'Permet de créer des rapports personnalisés', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions USER (Utilisateurs)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('USER:READ', 'Lire les utilisateurs', 'USER', 'READ', 'Permet de consulter les utilisateurs', TRUE, CURRENT_TIMESTAMP),
    ('USER:CREATE', 'Créer des utilisateurs', 'USER', 'CREATE', 'Permet de créer de nouveaux utilisateurs', TRUE, CURRENT_TIMESTAMP),
    ('USER:UPDATE', 'Modifier des utilisateurs', 'USER', 'UPDATE', 'Permet de modifier les utilisateurs', TRUE, CURRENT_TIMESTAMP),
    ('USER:DELETE', 'Supprimer des utilisateurs', 'USER', 'DELETE', 'Permet de supprimer des utilisateurs', TRUE, CURRENT_TIMESTAMP),
    ('USER:MANAGE_ROLES', 'Gérer les rôles utilisateurs', 'USER', 'MANAGE_ROLES', 'Permet de gérer les rôles des utilisateurs', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions CABINET (Cabinets comptables)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('CABINET:READ', 'Lire les cabinets', 'CABINET', 'READ', 'Permet de consulter les informations des cabinets', TRUE, CURRENT_TIMESTAMP),
    ('CABINET:CREATE', 'Créer des cabinets', 'CABINET', 'CREATE', 'Permet de créer de nouveaux cabinets', TRUE, CURRENT_TIMESTAMP),
    ('CABINET:UPDATE', 'Modifier des cabinets', 'CABINET', 'UPDATE', 'Permet de modifier les cabinets', TRUE, CURRENT_TIMESTAMP),
    ('CABINET:DELETE', 'Supprimer des cabinets', 'CABINET', 'DELETE', 'Permet de supprimer des cabinets', TRUE, CURRENT_TIMESTAMP),
    ('CABINET:MANAGE_USERS', 'Gérer les utilisateurs du cabinet', 'CABINET', 'MANAGE_USERS', 'Permet de gérer les utilisateurs du cabinet', TRUE, CURRENT_TIMESTAMP),
    ('CABINET:MANAGE_COMPANIES', 'Gérer les entreprises du cabinet', 'CABINET', 'MANAGE_COMPANIES', 'Permet de gérer les entreprises du cabinet', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions TIME_TRACKING (Suivi du temps)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('TIME_TRACKING:READ', 'Lire les temps', 'TIME_TRACKING', 'READ', 'Permet de consulter le suivi du temps', TRUE, CURRENT_TIMESTAMP),
    ('TIME_TRACKING:CREATE', 'Créer des entrées de temps', 'TIME_TRACKING', 'CREATE', 'Permet de créer des entrées de temps', TRUE, CURRENT_TIMESTAMP),
    ('TIME_TRACKING:UPDATE', 'Modifier des entrées de temps', 'TIME_TRACKING', 'UPDATE', 'Permet de modifier les entrées de temps', TRUE, CURRENT_TIMESTAMP),
    ('TIME_TRACKING:DELETE', 'Supprimer des entrées de temps', 'TIME_TRACKING', 'DELETE', 'Permet de supprimer des entrées de temps', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- Permissions INVOICE (Factures cabinet)
INSERT INTO permissions (permission_code, name, resource_type, action, description, is_system, created_at)
VALUES
    ('INVOICE:READ', 'Lire les factures', 'INVOICE', 'READ', 'Permet de consulter les factures', TRUE, CURRENT_TIMESTAMP),
    ('INVOICE:CREATE', 'Créer des factures', 'INVOICE', 'CREATE', 'Permet de créer des factures', TRUE, CURRENT_TIMESTAMP),
    ('INVOICE:UPDATE', 'Modifier des factures', 'INVOICE', 'UPDATE', 'Permet de modifier les factures', TRUE, CURRENT_TIMESTAMP),
    ('INVOICE:DELETE', 'Supprimer des factures', 'INVOICE', 'DELETE', 'Permet de supprimer des factures', TRUE, CURRENT_TIMESTAMP),
    ('INVOICE:MARK_PAID', 'Marquer factures payées', 'INVOICE', 'MARK_PAID', 'Permet de marquer les factures comme payées', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (permission_code) DO NOTHING;

-- ========== RÔLES SYSTÈME ==========

-- Rôle SUPER_ADMIN (accès complet)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('SUPER_ADMIN', 'Super administrateur avec accès complet au système', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- Rôle CABINET_MANAGER (gestionnaire de cabinet)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('CABINET_MANAGER', 'Gestionnaire de cabinet comptable', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- Rôle CABINET_USER (utilisateur de cabinet)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('CABINET_USER', 'Collaborateur d''un cabinet comptable', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- Rôle ACCOUNTANT (comptable)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('ACCOUNTANT', 'Comptable avec accès complet aux écritures', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- Rôle ACCOUNTANT_ASSISTANT (assistant comptable)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('ACCOUNTANT_ASSISTANT', 'Assistant comptable avec accès limité', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- Rôle VIEWER (consultation uniquement)
INSERT INTO roles (name, description, is_system, created_at)
VALUES ('VIEWER', 'Consultation des données sans modification', TRUE, CURRENT_TIMESTAMP)
ON CONFLICT (name) DO NOTHING;

-- ========== ASSOCIATION RÔLES - PERMISSIONS ==========

-- SUPER_ADMIN : Toutes les permissions
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'SUPER_ADMIN'
ON CONFLICT DO NOTHING;

-- CABINET_MANAGER : Gestion complète du cabinet
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'CABINET_MANAGER'
AND p.permission_code IN (
    'COMPANY:READ', 'COMPANY:CREATE', 'COMPANY:UPDATE',
    'JOURNAL_ENTRY:READ', 'JOURNAL_ENTRY:CREATE', 'JOURNAL_ENTRY:UPDATE', 'JOURNAL_ENTRY:VALIDATE',
    'CHART_OF_ACCOUNTS:READ', 'CHART_OF_ACCOUNTS:CREATE', 'CHART_OF_ACCOUNTS:UPDATE',
    'REPORT:READ', 'REPORT:EXPORT', 'REPORT:CREATE',
    'USER:READ', 'USER:CREATE', 'USER:UPDATE', 'USER:MANAGE_ROLES',
    'CABINET:READ', 'CABINET:UPDATE', 'CABINET:MANAGE_USERS', 'CABINET:MANAGE_COMPANIES',
    'TIME_TRACKING:READ', 'TIME_TRACKING:CREATE', 'TIME_TRACKING:UPDATE', 'TIME_TRACKING:DELETE',
    'INVOICE:READ', 'INVOICE:CREATE', 'INVOICE:UPDATE', 'INVOICE:DELETE', 'INVOICE:MARK_PAID'
)
ON CONFLICT DO NOTHING;

-- CABINET_USER : Utilisateur standard du cabinet
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'CABINET_USER'
AND p.permission_code IN (
    'COMPANY:READ',
    'JOURNAL_ENTRY:READ', 'JOURNAL_ENTRY:CREATE', 'JOURNAL_ENTRY:UPDATE',
    'CHART_OF_ACCOUNTS:READ',
    'REPORT:READ', 'REPORT:EXPORT',
    'TIME_TRACKING:READ', 'TIME_TRACKING:CREATE', 'TIME_TRACKING:UPDATE'
)
ON CONFLICT DO NOTHING;

-- ACCOUNTANT : Comptable avec accès aux écritures
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'ACCOUNTANT'
AND p.permission_code IN (
    'COMPANY:READ', 'COMPANY:UPDATE',
    'JOURNAL_ENTRY:READ', 'JOURNAL_ENTRY:CREATE', 'JOURNAL_ENTRY:UPDATE', 'JOURNAL_ENTRY:VALIDATE',
    'CHART_OF_ACCOUNTS:READ', 'CHART_OF_ACCOUNTS:CREATE', 'CHART_OF_ACCOUNTS:UPDATE',
    'REPORT:READ', 'REPORT:EXPORT', 'REPORT:CREATE'
)
ON CONFLICT DO NOTHING;

-- ACCOUNTANT_ASSISTANT : Assistant comptable
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'ACCOUNTANT_ASSISTANT'
AND p.permission_code IN (
    'COMPANY:READ',
    'JOURNAL_ENTRY:READ', 'JOURNAL_ENTRY:CREATE',
    'CHART_OF_ACCOUNTS:READ',
    'REPORT:READ', 'REPORT:EXPORT'
)
ON CONFLICT DO NOTHING;

-- VIEWER : Consultation uniquement
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.name = 'VIEWER'
AND p.permission_code IN (
    'COMPANY:READ',
    'JOURNAL_ENTRY:READ',
    'CHART_OF_ACCOUNTS:READ',
    'REPORT:READ'
)
ON CONFLICT DO NOTHING;

-- ========== LOGS ==========
DO $$
DECLARE
    permission_count INTEGER;
    role_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO permission_count FROM permissions WHERE is_system = TRUE;
    SELECT COUNT(*) INTO role_count FROM roles WHERE is_system = TRUE;

    RAISE NOTICE 'Permissions système créées: %', permission_count;
    RAISE NOTICE 'Rôles système créés: %', role_count;
END $$;
