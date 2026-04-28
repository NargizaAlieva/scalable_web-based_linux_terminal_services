-- Insert valid user
INSERT INTO app_users (username, email, role)
VALUES ('nargiza', 'nargiza@example.com', 'user');

-- Verify insert
SELECT * FROM app_users;

-- This should fail because username is UNIQUE
INSERT INTO app_users (username, email, role)
VALUES ('nargiza', 'nargiza2@example.com', 'admin');

-- This should fail because email is UNIQUE
INSERT INTO app_users (username, email, role)
VALUES ('nargiza2', 'nargiza@example.com', 'admin');

-- This should fail because port is outside the allowed range 1–65535
INSERT INTO connection_config (
    user_id,
    desktop_name,
    protocol,
    target_host,
    target_port
)
VALUES (
           (SELECT id FROM app_users WHERE username = 'bob'),
           'InvalidDesktop',
           'RDP',
           'desktop-service',
           70000
       );

-- Verify that only valid data remains
SELECT * FROM app_users;
SELECT * FROM connection_config;