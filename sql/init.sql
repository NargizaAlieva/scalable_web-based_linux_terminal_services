-- Idempotent schema (safe to run multiple times)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'protocol_type') THEN
        CREATE TYPE protocol_type AS ENUM ('RDP', 'SSH', 'VNC');
    END IF;
END$$;

CREATE TABLE IF NOT EXISTS app_users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE CHECK (email LIKE '%@%'),
    role VARCHAR(30) NOT NULL CHECK (role IN ('admin', 'user')),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS connection_config (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    desktop_name VARCHAR(100) NOT NULL CHECK (desktop_name <> ''),
    protocol protocol_type NOT NULL,
    target_host VARCHAR(100) NOT NULL CHECK (target_host <> ''),
    target_port INT NOT NULL CHECK (target_port > 0 AND target_port <= 65535)
);