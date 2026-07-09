-- Create the shared RDP connection pointing to our desktop pods.
-- Use WHERE NOT EXISTS because parent_id is NULL and PostgreSQL does not
-- consider NULL equal in unique constraints, so ON CONFLICT would not trigger.
INSERT INTO guacamole_connection (connection_name, protocol)
SELECT 'XFCE Desktop', 'rdp'
WHERE NOT EXISTS (
    SELECT 1
    FROM guacamole_connection
    WHERE connection_name = 'XFCE Desktop'
      AND parent_id IS NULL
);

-- max_connections_per_user is a real column on guacamole_connection, not a parameter.
-- One active session per user (standard terminal-service semantics): a second
-- RDP login as the same Linux user would steal the existing xrdp session, and
-- parallel sessions landing on different desktop pods would write to the same
-- NFS home directory concurrently. A second login attempt shows Guacamole's
-- "maximum number of simultaneous connections" error until the first
-- connection is closed.
UPDATE guacamole_connection
SET max_connections_per_user = 1
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL;

-- Connection parameters: where to connect and how.
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'hostname', 'desktop-service'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL
ON CONFLICT (connection_id, parameter_name)
DO UPDATE SET parameter_value = EXCLUDED.parameter_value;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'port', '3389'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL
ON CONFLICT (connection_id, parameter_name)
DO UPDATE SET parameter_value = EXCLUDED.parameter_value;

-- xrdp uses a self-signed cert, so we skip verification.
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'ignore-cert', 'true'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL
ON CONFLICT (connection_id, parameter_name)
DO UPDATE SET parameter_value = EXCLUDED.parameter_value;

-- ${GUAC_USERNAME} is replaced at runtime with the logged-in user's name.
-- user-sync (Kubernetes) and DESKTOP_USERS (Compose) set the Linux password
-- equal to the username for this course/demo environment.
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'username', '${GUAC_USERNAME}'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL
ON CONFLICT (connection_id, parameter_name)
DO UPDATE SET parameter_value = EXCLUDED.parameter_value;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'password', '${GUAC_USERNAME}'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
  AND parent_id IS NULL
ON CONFLICT (connection_id, parameter_name)
DO UPDATE SET parameter_value = EXCLUDED.parameter_value;

-- Create the database-side "all-users" group.
-- Keycloak has a matching default group (/all-users): every user joins it
-- automatically and a group membership mapper exposes it through the OIDC
-- groups claim.
INSERT INTO guacamole_entity (name, type)
VALUES ('all-users', 'USER_GROUP')
ON CONFLICT (type, name) DO NOTHING;

INSERT INTO guacamole_user_group (entity_id, disabled)
SELECT entity_id, false
FROM guacamole_entity
WHERE name = 'all-users'
  AND type = 'USER_GROUP'
ON CONFLICT DO NOTHING;

-- Grant all-users READ access to the shared desktop connection.
INSERT INTO guacamole_connection_permission (entity_id, connection_id, permission)
SELECT g.entity_id, c.connection_id, 'READ'
FROM guacamole_entity g
JOIN guacamole_connection c
  ON c.connection_name = 'XFCE Desktop'
 AND c.parent_id IS NULL
WHERE g.name = 'all-users'
  AND g.type = 'USER_GROUP'
ON CONFLICT DO NOTHING;

-- Remove the legacy per-user provisioning hook when upgrading an existing DB.
DROP TRIGGER IF EXISTS auto_grant_on_user_create ON guacamole_entity;
DROP FUNCTION IF EXISTS auto_provision_oidc_user();

-- The upstream schema creates guacadmin/guacadmin with full privileges.
-- Authentication is delegated to Keycloak, so remove that known local account.
DELETE FROM guacamole_entity
WHERE name = 'guacadmin'
  AND type = 'USER';
