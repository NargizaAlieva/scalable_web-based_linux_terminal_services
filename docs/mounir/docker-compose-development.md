# Docker Compose Development Environment

## Purpose

The Docker Compose setup is a local development environment for the main Group 7 services. It is not the production deployment; production still runs on Kubernetes. I used it to check service configuration, database initialization and the basic Guacamole-to-desktop path without recreating the full kind cluster every time.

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

Expected result for `docker compose ps`:

- `postgres`, `keycloak`, `guacd`, `desktop` and `guacamole` are listed
- the services are running or healthy after startup has finished
- Guacamole is published on `localhost:8080`
- Keycloak is published on `localhost:8081`
- the desktop RDP port is published on `localhost:3389`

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

## Troubleshooting

If containers do not start, check the container status and logs first:

```bash
docker compose ps
docker compose logs <service-name>
```

If there is a port conflict, another local service may already use `8080`, `8081` or `3389`. Stop the other service or change the local port mapping in `docker-compose.yml` for local testing.

If environment values are missing, create `.env` from `.env.example` and fill in the local placeholder values:

```bash
cp .env.example .env
```

If Guacamole redirects to Keycloak but login fails, check that the local Keycloak realm was imported into a fresh database and that `GUACAMOLE_OIDC_CLIENT_SECRET` matches the client secret. When testing a changed realm locally, recreate the development volume:

```bash
docker compose down -v
docker compose up -d --build
```

If Keycloak is reachable from the browser but Guacamole still reports an OIDC error, check the local URLs in `docker-compose.yml`. Browser-facing URLs use `localhost:8081`, while container-to-container URLs use the Docker service name `keycloak`.
