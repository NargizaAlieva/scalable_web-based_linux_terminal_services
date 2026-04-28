-- Clean previous test data
DELETE FROM connection_config;
DELETE FROM app_users;

-- Insert test users
INSERT INTO app_users (username, email, role)
VALUES
    ('nargiza', 'nargiza@hof-university.de', 'admin'),
    ('zhanetta', 'zhanetta@hof-university.de', 'user'),
    ('altynai', 'altynai@hof-university.de', 'user');

-- Read all users
SELECT * FROM app_users;

-- Update user role
UPDATE app_users
SET role = 'user'
WHERE username = 'nargiza';

-- Read updated user
SELECT * FROM app_users
WHERE username = 'nargiza';

-- Insert connection configuration for Nargiza
INSERT INTO connection_config (
    user_id,
    desktop_name,
    protocol,
    target_host,
    target_port
)
VALUES (
           (SELECT id FROM app_users WHERE username = 'nargiza'),
           'Desktop-1',
           'RDP',
           'desktop-service',
           3389
       );

-- Read connection configuration
SELECT * FROM connection_config;

-- Test delete of Nargiza
DELETE FROM app_users
WHERE username = 'nargiza';

-- Verify Nargiza was deleted
SELECT * FROM app_users;

-- Verify related connection configuration was deleted automatically
SELECT * FROM connection_config;