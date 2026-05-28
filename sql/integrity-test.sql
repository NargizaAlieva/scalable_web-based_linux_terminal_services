-- Clean previous test data
DELETE FROM app_users WHERE username = 'testuser';

-- Insert valid user
INSERT INTO app_users (username, email, role)
VALUES ('testuser', 'testuser@example.com', 'user');

-- Verify insert
SELECT * FROM app_users;

-- This should fail because username is UNIQUE
INSERT INTO app_users (username, email, role)
VALUES ('testuser', 'testuser2@example.com', 'admin');

-- This should fail because email is UNIQUE
INSERT INTO app_users (username, email, role)
VALUES ('testuser2', 'testuser@example.com', 'admin');

-- This should fail because port is outside the allowed range 1–65535
INSERT INTO connection_config (
    user_id,
    desktop_name,
    protocol,
    target_host,
    target_port
)
VALUES (
           (SELECT id FROM app_users WHERE username = 'testuser'),
           'InvalidDesktop',
           'RDP',
           'desktop-service',
           70000
       );

-- Verify that only valid data remains
SELECT * FROM app_users;
SELECT * FROM connection_config;