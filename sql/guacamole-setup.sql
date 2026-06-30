-- Guacamole Setup Script
-- Safe to run multiple times (all inserts use ON CONFLICT DO NOTHING)

-- Create the shared RDP connection pointing to our desktop pods
INSERT INTO guacamole_connection (connection_name, protocol)
VALUES ('XFCE Desktop', 'rdp')
    ON CONFLICT (connection_name, parent_id) DO NOTHING;

-- Connection parameters: where to connect and how
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'hostname', 'desktop-service'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'port', '3389'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

-- xrdp uses a self-signed cert, so we skip verification
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'ignore-cert', 'true'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

-- ${GUAC_USERNAME} is replaced at runtime with the logged-in user's name,
-- so each user automatically logs into the desktop as themselves
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'username', '${GUAC_USERNAME}'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'password', '${GUAC_USERNAME}'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

-- One desktop session per user: second browser gets rejected cleanly
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'max-connections-per-user', '1'
FROM guacamole_connection WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

-- Create the database-side "all-users" group and grant it READ access to the
-- desktop. Keycloak includes the same group name in the OIDC "groups" claim.
-- Guacamole's PostgreSQL extension associates external groups with database
-- groups by name, so no per-user database provisioning is required.
INSERT INTO guacamole_entity (name, type)
VALUES ('all-users', 'USER_GROUP')
    ON CONFLICT DO NOTHING;

INSERT INTO guacamole_user_group (entity_id, disabled)
SELECT entity_id, false FROM guacamole_entity
WHERE name = 'all-users' AND type = 'USER_GROUP'
    ON CONFLICT DO NOTHING;

INSERT INTO guacamole_connection_permission (entity_id, connection_id, permission)
SELECT g.entity_id, c.connection_id, 'READ'
FROM guacamole_entity g, guacamole_connection c
WHERE g.name = 'all-users' AND g.type = 'USER_GROUP'
  AND c.connection_name = 'XFCE Desktop'
    ON CONFLICT DO NOTHING;

-- Remove the legacy per-user provisioning hook when upgrading an existing
-- database. OIDC group association replaces this trigger.
DROP TRIGGER IF EXISTS auto_grant_on_user_create ON guacamole_entity;
DROP FUNCTION IF EXISTS auto_provision_oidc_user();
