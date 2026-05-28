-- Create Guacamole user matching Keycloak username
INSERT INTO guacamole_entity (name, type)
VALUES ('testuser', 'USER')
    ON CONFLICT (type, name) DO NOTHING;

INSERT INTO guacamole_user (
    entity_id,
    password_hash,
    password_date
)
SELECT
    entity_id,
    decode('', 'hex'),
    CURRENT_TIMESTAMP
FROM guacamole_entity
WHERE name = 'testuser'
  AND type = 'USER'
  AND NOT EXISTS (
    SELECT 1
    FROM guacamole_user u
    WHERE u.entity_id = guacamole_entity.entity_id
);

-- Create RDP desktop connection
INSERT INTO guacamole_connection (
    connection_name,
    protocol
)
VALUES (
           'XFCE Desktop',
           'rdp'
       )
    ON CONFLICT (connection_name, parent_id) DO NOTHING;

-- Add connection parameters
INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'hostname', 'desktop-service'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT (connection_id, parameter_name) DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'port', '3389'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT (connection_id, parameter_name) DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'username', 'desktopuser'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT (connection_id, parameter_name) DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'password', 'desktoppass'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT (connection_id, parameter_name) DO NOTHING;

INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
SELECT connection_id, 'ignore-cert', 'true'
FROM guacamole_connection
WHERE connection_name = 'XFCE Desktop'
    ON CONFLICT (connection_id, parameter_name) DO NOTHING;

-- Give testuser permission to see/use desktop
INSERT INTO guacamole_connection_permission (
    entity_id,
    connection_id,
    permission
)
SELECT
    e.entity_id,
    c.connection_id,
    'READ'
FROM guacamole_entity e
         JOIN guacamole_connection c ON c.connection_name = 'XFCE Desktop'
WHERE e.name = 'testuser'
  AND e.type = 'USER'
    ON CONFLICT (entity_id, connection_id, permission) DO NOTHING;