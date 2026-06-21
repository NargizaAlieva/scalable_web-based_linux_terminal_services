# Docker Compose Development Environment

## Purpose

The Docker Compose setup provides a local development environment for the core Group 7 services. It is not the production deployment; production is still based on Kubernetes. The Compose file is useful for checking service configuration, database initialization and the basic Guacamole-to-desktop path without recreating the full kind cluster.

## Files

- `docker-compose.yml`
- `.env.example`
- `docker/dev/postgres-init/01-create-databases.sql`
- `docker/dev/postgres-init/02-load-guacamole-schema.sh`
- `sql/guacamole-initdb.sql`
- `sql/guacamole-setup.sql`

## Services

| Service | Purpose | Local Port |
| --- | --- | --- |
| `postgres` | PostgreSQL database for Keycloak and Guacamole | internal only |
| `keycloak` | Identity provider with the `group7` realm import | `8081` |
| `guacd` | Guacamole proxy daemon | internal only |
| `desktop` | Debian XFCE xrdp desktop container | `3389` |
| `guacamole` | Browser-based desktop access | `8080` |

## Local Secrets

Create a local `.env` file from the example:

```bash
cp .env.example .env
```

Update at least:

```text
POSTGRES_PASSWORD
KEYCLOAK_ADMIN_PASSWORD
GUACAMOLE_OIDC_CLIENT_SECRET
```

The OIDC client secret must match the `guacamole` client configured in the imported Keycloak realm. The repository stores only placeholder/example values.

## Start

```bash
docker compose up -d
```

Check the containers:

```bash
docker compose ps
docker compose logs guacamole
```

Access points:

- Guacamole: `http://localhost:8080/guacamole/`
- Keycloak: `http://localhost:8081/`
- RDP test port: `localhost:3389`

## Stop

```bash
docker compose down
```

Remove local database state:

```bash
docker compose down -v
```

## Notes

- The Postgres init wrapper creates `guacamole_db` and loads `sql/guacamole-initdb.sql` and `sql/guacamole-setup.sql`.
- The desktop container is built from `backend/desktop/Dockerfile`, matching the current desktop backend path in the repository.
- If the Guacamole login redirects to Keycloak but returns an OIDC error, check that `GUACAMOLE_OIDC_CLIENT_SECRET` matches the Keycloak client secret.
