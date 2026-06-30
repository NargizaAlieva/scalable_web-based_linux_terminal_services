#!/usr/bin/env bash
set -e

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname guacamole_db \
  --file /docker-entrypoint-initdb.d/sql/guacamole-initdb.sql

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname guacamole_db \
  --file /docker-entrypoint-initdb.d/sql/guacamole-setup.sql
