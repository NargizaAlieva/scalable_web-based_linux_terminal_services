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

-- Create "all-users" group and grant it READ access to the desktop.
-- New users are added to this group automatically by the trigger below.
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

-- Trigger: fires when the CronJob inserts a new user into guacamole_entity.
-- Creates the required guacamole_user record and adds the user to all-users group.
-- Password hash is a dummy value -- users authenticate via Keycloak, not Guacamole.
CREATE OR REPLACE FUNCTION auto_provision_oidc_user()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.type = 'USER' THEN
    INSERT INTO guacamole_user (entity_id, password_hash, password_salt, password_date)
    VALUES (
      NEW.entity_id,
      decode('CA458A7D494E3BE824F5E1E175A1556C0F8EEF2C2D7DF3633BEC4A29C4411960', 'hex'),
      decode('FE24ADC5E11E2B25288D1704ABE67A79E342ECC26064CE69C5B3177795A82264', 'hex'),
      NOW()
    )
    ON CONFLICT DO NOTHING;

INSERT INTO guacamole_user_group_member (user_group_id, member_entity_id)
SELECT g.user_group_id, NEW.entity_id
FROM guacamole_user_group g
         JOIN guacamole_entity ge ON g.entity_id = ge.entity_id AND ge.name = 'all-users'
    ON CONFLICT DO NOTHING;
END IF;
RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER auto_grant_on_user_create
  AFTER INSERT ON guacamole_entity
  FOR EACH ROW EXECUTE FUNCTION auto_provision_oidc_user();
