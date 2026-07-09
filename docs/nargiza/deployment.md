# Deployment

## Overview

This document describes how the authentication, database, Guacamole, desktop,
backup, and user-provisioning parts of the project were deployed and improved
over time.

For a fresh installation, the current deployment should be done through:

```text
README.md
k8s/kustomization.yaml
scripts/setup/configure-secrets.sh
scripts/setup/init-guacamole-db.sh
```

Some earlier weekly sections describe older implementations. These are kept as
project history, but the current implementation is based on:

- CloudNativePG for PostgreSQL high availability
- Keycloak with HA clustering
- Guacamole with OIDC authentication
- MinIO for PostgreSQL backups
- NFS-backed RWX storage for desktop home directories
- a continuous `user-sync` Deployment
- Debian 13 based custom images for custom-built components

---

# Week 1: Concept and Design

## Components

The initial architecture separated the system into dedicated components:

| Component | Responsibility |
|---|---|
| Keycloak | Authentication, users, roles, sessions |
| PostgreSQL | Persistent database storage |
| Guacamole | Browser-based remote desktop access |
| Desktop backend | Linux desktop sessions |
| MinIO | Backup storage for PostgreSQL |

---

## Namespaces

The main namespaces are:

| Namespace | Purpose |
|---|---|
| `auth` | Keycloak and user-sync |
| `db` | PostgreSQL and MinIO |
| `backend` | Guacamole and desktop pods |

This separation makes the system easier to manage and allows stricter access
control through Kubernetes RBAC and NetworkPolicies.

---

## Initial Deployment Idea

The first design used Kubernetes Deployments and Services:

- Deployments manage running application pods.
- Services provide stable internal DNS names.
- Components communicate through Kubernetes DNS instead of fixed IP addresses.

The high-level flow was:

```text
User -> Guacamole -> Keycloak -> PostgreSQL
                 -> Desktop backend
```

PostgreSQL was identified as the component that needs persistent storage,
because authentication and application data must survive pod restarts.

---

## Summary

Week 1 defined the basic system architecture and the separation between
authentication, database, and desktop access components.

---

# Week 2: Initial PostgreSQL Deployment

## Historical Single-Pod Version

The first PostgreSQL version used a normal Kubernetes Deployment.

Historical configuration:

| Setting | Value |
|---|---|
| Image | `postgres:16` |
| Replicas | `1` |
| Port | `5432` |
| Service | `postgres-service` |
| Service type | `ClusterIP` |

Credentials were stored in Kubernetes Secrets, and non-sensitive configuration
was stored in a ConfigMap.

---

## Internal Connectivity

The first PostgreSQL deployment was tested with a temporary PostgreSQL client
pod. The database was reachable through the internal service name:

```text
postgres-service
```

This confirmed that Kubernetes DNS and ClusterIP routing worked.

---

## Current Status

This single-pod PostgreSQL setup is historical.

It was later replaced by a 3-instance CloudNativePG cluster because a
single-pod database is a single point of failure and does not satisfy the
high-availability requirement.

---

# Week 4: Initial Keycloak Deployment

## Historical Single-Instance Version

Keycloak was first deployed as a single pod.

Historical configuration:

| Setting | Value |
|---|---|
| Image | `quay.io/keycloak/keycloak:26.0` |
| Replicas | `1` |
| Port | `8080` |
| Mode | `start-dev` |
| Database host | `postgres-service.db.svc.cluster.local` |

Keycloak used PostgreSQL as an external database for realm data, users, roles,
clients, and sessions.

---

## Service

Keycloak was exposed inside the cluster through:

```text
keycloak-service.auth.svc.cluster.local
```

---

## Current Status

This first Keycloak deployment was later replaced with a production-mode
high-availability setup using a custom Debian 13 based Keycloak image.

---

# Week 5: Keycloak and Guacamole Integration

## Overview

Keycloak was integrated with Guacamole using OpenID Connect.

The goal was centralized authentication:

```text
Users log in with Keycloak, not with local Guacamole passwords.
```

---

## Keycloak Client

A Keycloak client named `guacamole` was created for the Guacamole application.

The client configuration includes:

- OIDC standard flow
- redirect URI for Guacamole
- web origin for the browser
- client secret stored in Kubernetes Secret

Earlier local testing used:

```text
http://localhost:8081/guacamole/*
```

The current ingress-based setup uses the configured project hostnames instead
of only localhost.

---

## Guacamole OIDC Configuration

Guacamole was configured with OIDC variables such as:

- `OPENID_ENABLED`
- `OPENID_CLIENT_ID`
- `OPENID_CLIENT_SECRET`
- `OPENID_AUTHORIZATION_ENDPOINT`
- `OPENID_JWKS_ENDPOINT`
- `OPENID_ISSUER`
- `OPENID_REDIRECT_URI`
- `OPENID_USERNAME_CLAIM_TYPE`

During debugging, it was important that the issuer, redirect URI, authorization
endpoint, and JWKS endpoint used a consistent scheme.

The current ingress-based setup must keep the issuer, authorization endpoint,
redirect URI, and JWKS endpoint consistent. TLS support and the final HTTPS
validation are documented separately in Week 10.

---

## Authentication Flow

The login flow is:

```text
User -> Guacamole -> Keycloak -> OIDC token -> Guacamole -> Desktop
```

Steps:

1. User opens Guacamole.
2. Guacamole redirects the user to Keycloak.
3. Keycloak authenticates the user.
4. Keycloak returns an OIDC token.
5. Guacamole validates the token.
6. Guacamole grants access to the desktop connection.

---

## Realm Import

To make the setup reproducible, the Keycloak realm export is stored in the
repository and mounted into the Keycloak container.

The realm includes:

- `group7` realm
- project users and roles
- Guacamole OIDC client
- group/claim configuration used by Guacamole

Keycloak starts with realm import enabled.

Important note:

Keycloak imports the realm only if it does not already exist. If the realm
already exists, startup import is skipped. Later changes require explicit
migration or a clean re-import.

---

## Summary

Week 5 added centralized login through Keycloak and Guacamole OIDC integration.

---

# Week 6: PostgreSQL Persistence

## Historical PVC Setup

The first persistence setup used a PVC for the single PostgreSQL pod.

Historical values:

| Setting | Value |
|---|---|
| PVC | `postgres-pvc` |
| Namespace | `db` |
| Access mode | `ReadWriteOnce` |
| Storage | `1Gi` |
| Mount path | `/var/lib/postgresql/data` |
| PGDATA | `/var/lib/postgresql/data/pgdata` |

This allowed data to survive a restart of the single PostgreSQL pod.

---

## Current Status

This single-pod PVC setup is historical.

In the current implementation, persistent volumes are created and managed by
CloudNativePG for each PostgreSQL instance in the cluster.

---

# Week 7: High-Availability PostgreSQL with CloudNativePG

## Overview

The single-pod PostgreSQL deployment was replaced with a 3-instance
CloudNativePG cluster.

This was required because the assignment expects a high-availability database
layer.

---

## CloudNativePG Operator

CloudNativePG was installed with the official operator manifest, version
`cnpg-1.25.0` (`release-1.25`):

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.25/releases/cnpg-1.25.0.yaml
```

The operator runs in:

```text
cnpg-system
```

The `--server-side` flag is used because CNPG CRDs are large.

---

## CNPG Cluster

The PostgreSQL cluster is defined in:

```text
k8s/db/postgres/cnpg-cluster.yaml
```

Main configuration:

| Setting | Value |
|---|---|
| Instances | `3` |
| Primary | `1` active primary |
| Replicas | `2` streaming replicas |
| Storage | `1Gi` per instance |
| App secret | `postgres-app-secret` |
| Superuser secret | `postgres-superuser-secret` |

Both required databases are hosted in the same cluster:

| Database | Purpose |
|---|---|
| `postgres_db` | Keycloak / project database |
| `guacamole_db` | Guacamole database |

`guacamole_db` is created during initialization.

---

## Service Endpoints

CloudNativePG creates stable services:

| Service | DNS | Purpose |
|---|---|---|
| Read-write | `postgres-cluster-rw.db.svc.cluster.local` | Used by Keycloak and Guacamole |
| Read-only | `postgres-cluster-ro.db.svc.cluster.local` | Available for read-only workloads |

Keycloak and Guacamole were updated from the old hostname:

```text
postgres-service.db.svc.cluster.local
```

to the current read-write endpoint:

```text
postgres-cluster-rw.db.svc.cluster.local
```

---

## Schema Initialization

The current setup initializes the Guacamole database through:

```text
scripts/setup/init-guacamole-db.sh
```

The script discovers the current CNPG primary and reads credentials from
Kubernetes Secrets.

This replaced older manual commands that used hardcoded passwords.

---

## Validation

The CNPG cluster was validated by:

- checking cluster health
- deleting a replica pod
- deleting the primary pod
- verifying automatic failover
- checking that data remained available after recovery

Important note:

Failover can cause a short interruption while a new primary is promoted and
applications reconnect. The test proves automatic recovery, not guaranteed zero
downtime.

---

## Summary

Week 7 migrated PostgreSQL to CloudNativePG and added database high
availability with automatic failover and persistent storage.

---

# Week 8: Keycloak High Availability

## Overview

Keycloak was moved from single-instance development mode to a high-availability
setup.

The goal was to run multiple Keycloak pods, share sessions between them, and
allow scaling.

---

## Production Mode

Keycloak was switched from:

```text
start-dev
```

to:

```text
start
```

This is the production mode used by the current deployment.

---

## Clustering

Keycloak uses Infinispan for distributed caching.

The final clustering mechanism is:

```text
jdbc-ping
```

This means Keycloak discovers cluster members through the shared PostgreSQL
database instead of Kubernetes DNS discovery.

Earlier DNS/headless-service discovery notes are historical. The current
implementation uses `jdbc-ping`.

---

## Cluster Ports

Keycloak cluster communication requires:

| Port | Purpose |
|---|---|
| `7800` | main JGroups cluster communication |
| `57800` | FD_SOCK2 failure detection |

The additional port `57800` was found during testing by checking
`/proc/net/tcp6` inside a running Keycloak pod.

The NetworkPolicy was updated to allow both ports between Keycloak pods.

---

## HPA

Keycloak uses a HorizontalPodAutoscaler.

Current values:

| Setting | Value |
|---|---|
| Minimum replicas | `2` |
| Maximum replicas | `5` |
| CPU target | `80%` |

The HPA manages the number of Keycloak replicas.

---

## Database Connection Pool

Keycloak's database pool was limited to avoid exhausting PostgreSQL
connections when Keycloak scales up.

The important setting is:

```text
KC_DB_POOL_MAX_SIZE=10
```

With a maximum of 5 Keycloak replicas, this limits Keycloak to about 50
database connections.

---

## Sticky Sessions

The Keycloak Ingress uses sticky sessions.

This keeps requests from the same browser on the same Keycloak pod during a
normal session, while Infinispan still allows failover between replicas.

The cookie name is:

```text
KEYCLOAK_ROUTE
```

The Ingress also uses a larger proxy buffer to avoid problems with large OIDC
headers.

---

## Summary

Keycloak now runs with multiple replicas, `jdbc-ping` clustering, sticky
sessions, and HPA-based scaling.

---

# Week 8: User Synchronization

## CronJob Version

The first automatic user synchronization version was a CronJob.

It ran every minute and:

1. fetched an admin token from Keycloak
2. listed users in the `group7` realm
3. inserted users into Guacamole
4. created Linux users in desktop pods through `kubectl exec`

This worked, but had problems:

- tools were installed on every run
- new users could wait up to 60 seconds
- a slow run could be killed by the job deadline
- per-user Guacamole inserts duplicated identity data from Keycloak

---

## Continuous User-Sync Deployment

The CronJob was replaced with a Deployment.

Current files:

```text
backend/user-sync/
k8s/auth/user-sync-deployment.yaml
k8s/auth/user-sync-rbac.yaml
```

The image is:

```text
user-sync:1.0
```

The custom image includes the required tools:

- `curl`
- `jq`
- `bash`
- `kubectl`

The sync loop runs every:

```text
30 seconds
```

---

## Current Guacamole Access Model

The current implementation no longer needs to insert every user into
`guacamole_entity` manually.

Instead:

- `sql/guacamole-setup.sql` creates an `all-users` group
- the group receives permission to access the shared desktop connection
- Keycloak exposes the user's group through the OIDC `groups` claim
- Guacamole reads this claim at login time

Because of this, `sync.sh` now focuses on creating Linux users in desktop pods.

---

## Kubectl In-Cluster Discovery Bug

During testing, `kubectl` inside the `user-sync` pod failed with:

```text
dial tcp [::1]:8080: connect: connection refused
```

The cause was the flag:

```text
--request-timeout=15s
```

For the used `kubectl` client version, this flag broke in-cluster API server
discovery.

The fix was to remove `--request-timeout` from the `kubectl` calls in
`sync.sh`.

---

## Summary

The final user-sync implementation is a continuous Deployment with a custom
image and a 30-second sync loop. Guacamole access is handled through the OIDC
`all-users` group, while `sync.sh` provisions Linux users in desktop pods.

---

# Week 8: Desktop Persistent Home Directory

## Overview

Desktop home directories must persist across pod restarts and be available
across desktop replicas.

---

## Current PVC

The current implementation uses:

| Setting | Value |
|---|---|
| PVC | `desktop-home-pvc` |
| Namespace | `backend` |
| Access mode | `ReadWriteMany` |
| Storage class | `nfs` |
| Storage | `5Gi` |
| Mount path | `/home` |

---

## Why RWX/NFS Is Needed

Desktop pods are spread across different worker nodes with
`topologySpreadConstraints`.

Because of this, `ReadWriteOnce` is not enough. The home directory volume must
support access from multiple nodes, so an NFS-backed `ReadWriteMany` PVC is used.

Earlier RWO notes are historical and should not be treated as the current
design.

---

## Summary

User home directories are stored on shared persistent storage. Files survive
pod restarts and remain available across desktop replicas.

---

# Week 8: PostgreSQL Backup with MinIO

## Overview

PostgreSQL backups were configured through CloudNativePG and MinIO.

MinIO runs inside the `db` namespace and acts as an S3-compatible object store.

---

## MinIO

MinIO resources are stored in:

```text
k8s/db/minio/
```

Main resources:

- `minio-secret.yaml`
- `minio-pvc.yaml`
- `minio-deployment.yaml`
- `minio-service.yaml`
- `minio-init-job.yaml`

The init job creates the bucket:

```text
cnpg-backup
```

---

## CNPG Backup Configuration

The CNPG cluster writes backups to:

```text
s3://cnpg-backup/
```

through (TLS, verified against the `minio-tls` CA):

```text
https://minio-service.db.svc.cluster.local:9000
```

Backups are retained for:

```text
7 days
```

---

## Scheduled Backup

The ScheduledBackup runs daily at 02:00.

CNPG uses a six-field cron format:

```text
0 0 2 * * *
```

The first backup runs immediately when the ScheduledBackup is applied.

---

## Recovery

The isolated recovery test is defined in:

```text
k8s/db/postgres/cnpg-recovery-example.yaml
```

The recovery manifest is intentionally not included in production
Kustomization.

CloudNativePG restores into a separate cluster instead of overwriting the
running production cluster.

---

## Limitation

MinIO runs inside the same kind cluster.

This validates database-level backup and restore, but it does not protect
against losing the whole kind host. A production deployment should use an
external object store.

---

# Week 9: Debian 13 Custom Images and Hardening Fixes

## Overview

The professor clarified that custom-built components should run on Debian 13.

Because of this, the custom Keycloak and PostgreSQL images were replaced with
Debian 13 based images.

MinIO was kept as-is because it is not a custom-built mandatory Topic 4.2
component.

---

## Keycloak Debian 13 Image

The Keycloak image was built from the official Keycloak release distribution on
top of Debian 13.

Image:

```text
keycloak-debian13:26.6.3
```

Build and load:

```bash
docker build -t keycloak-debian13:26.6.3 backend/keycloak/
kind load docker-image keycloak-debian13:26.6.3 --name group7-cluster
```

The image runs as a non-root `keycloak` user with OpenJDK 21.

---

## Keycloak Realm Import Permission Bug

A real bug was found during testing.

The realm import ConfigMap is mounted under:

```text
/opt/keycloak/data/import/
```

Because the Keycloak distribution did not already contain the `data/`
directory, Kubernetes created it at pod startup as `root`.

This broke Keycloak writes to:

```text
/opt/keycloak/data/keycloak-truststore.p12
```

with a permission error.

Fix:

- create `/opt/keycloak/data/import` during the image build
- change ownership to the `keycloak` user before runtime

---

## PostgreSQL Debian 13 Image

The PostgreSQL image was built from Debian 13 packages.

Image:

```text
postgres-debian13:17.2
```

Build and load:

```bash
docker build -t postgres-debian13:17.2 backend/postgres/
kind load docker-image postgres-debian13:17.2 --name group7-cluster
```

The image includes:

- PostgreSQL 17
- `barman-cli-cloud`

---

## PostgreSQL Image Fixes for CNPG

Two issues had to be fixed.

### PostgreSQL Binaries Not on PATH

Debian installs PostgreSQL binaries under:

```text
/usr/lib/postgresql/17/bin
```

CNPG expects commands like `initdb`, `postgres`, `pg_ctl`,
`pg_controldata`, and `pg_basebackup` to be available.

Fix:

```text
ENV PATH=/usr/lib/postgresql/17/bin:$PATH
```

### UID/GID Compatibility

CloudNativePG expects the `postgres` user to use uid/gid:

```text
26:26
```

Debian creates the `postgres` user differently, and gid `26` was already used
by the `tape` group.

Fix:

- free gid `26` from `tape`
- remap the `postgres` user to uid/gid `26:26`

---

## Image Validation

The new PostgreSQL image was tested on an isolated CNPG cluster before updating
the production cluster.

Validated:

- cluster bootstrap
- 3-instance replication
- primary failover
- WAL archiving
- backup to MinIO
- restore from MinIO

After validation, the production cluster was updated and existing Keycloak and
Guacamole data remained available.

---

---

## Image Versioning

Custom images were tagged with explicit versions instead of `latest`.

Examples:

- `desktop:1.0`
- `user-sync:1.0`
- `keycloak-debian13:26.6.3`
- `postgres-debian13:17.2`

This avoids `imagePullPolicy: Always` trying to pull locally built images from a
non-existing external registry.

---

## Summary

Week 9 moved custom-built components to Debian 13 based images and fixed several
real rollout issues:

- Keycloak realm import directory permissions
- PostgreSQL binary PATH for CNPG
- PostgreSQL uid/gid compatibility with CNPG
- missing Keycloak cluster port `57800`
- Keycloak database pool size
- image versioning

---

# Week 10: TLS Support and Final Auth/Database Validation

## Overview

Week 10 added local TLS support for the externally exposed authentication flow
and performed final validation of the authentication and database layers before
submission.

The goal was to make the local kind setup more secure without treating the
self-signed certificates as production certificates.

---

## Guacamole TLS

Guacamole can serve HTTPS through the `hello.local` ingress.

The TLS Secret is generated by:

```bash
bash scripts/setup/generate-guacamole-tls.sh
```

The script creates a self-signed certificate and stores it as a Kubernetes TLS
Secret in the `backend` namespace.

This certificate is only for local kind development. Browsers show a certificate
warning because the certificate is self-signed.

---

## Keycloak TLS

Keycloak can serve HTTPS through the `keycloak.local` ingress.

The TLS Secret is generated by:

```bash
bash scripts/setup/generate-keycloak-tls.sh
```

The script creates the `keycloak-tls-secret` Secret in the `auth` namespace. The
certificate is self-signed and intended only for local kind testing.

The script uses:

- a 4096-bit RSA key
- SHA-256 certificate signature
- Subject Alternative Name for `keycloak.local`
- server authentication key usage

---

## Database Connection and Backup TLS

TLS inside the cluster covers the database paths as well:

- Keycloak connects to PostgreSQL with `sslmode=verify-full`. The CNPG CA is
  copied into the `auth` namespace by `scripts/setup/sync-postgres-ca.sh`, so
  Keycloak verifies that it talks to the real database server, not just an
  encrypted endpoint.
- PostgreSQL ships WAL archives and backups to MinIO over HTTPS. MinIO serves
  the certificate from the `minio-tls` Secret, generated by
  `scripts/setup/generate-minio-tls.sh`, and CloudNativePG verifies it through
  the `endpointCA` reference in `k8s/db/postgres/cnpg-cluster.yaml`.

Production deployments should use trusted certificates and should enforce HTTPS.

---

## OIDC HTTPS Configuration and Regression Check

During testing, the Guacamole-Keycloak OIDC flow was sensitive to mismatched
schemes. The issuer, authorization endpoint, redirect URI, and JWKS endpoint
must use a consistent configuration.

A previous inconsistent change to HTTPS caused the browser to hit certificate
issues and caused Keycloak warnings about a non-secure context. Direct Keycloak
login still worked, so the issue was isolated to the Guacamole-Keycloak OIDC
redirect flow.

For the final TLS setup, the external browser-facing OIDC URLs can use HTTPS:

```text
https://keycloak.local/auth/realms/group7/...
https://hello.local/guacamole/
```

The internal Kubernetes service endpoint can remain HTTP because it stays inside
the cluster:

```text
http://keycloak-service.auth.svc.cluster.local:8080/auth/realms/group7/protocol/openid-connect/certs
```

The Keycloak realm keeps both HTTP and HTTPS redirect URIs for local testing
compatibility.

---

## Final Authentication Validation

The authentication layer was validated by checking that:

- Keycloak starts successfully
- Keycloak is reachable through the ingress
- the `group7` realm is imported
- the Guacamole OIDC client exists
- redirect URIs include the required Guacamole URLs
- Guacamole redirects users to Keycloak
- Keycloak login returns users back to Guacamole
- the Guacamole session works after login
- Keycloak replicas stay healthy
- Keycloak readiness and liveness probes pass
- Keycloak HPA remains configured

---

## Final Database Validation

The database layer was validated by checking that:

- the CloudNativePG cluster starts successfully
- PostgreSQL runs with 3 instances
- one primary and replica instances are available
- Keycloak can connect to PostgreSQL
- Guacamole can connect to PostgreSQL
- replication works between PostgreSQL instances
- failover works when the primary pod is deleted
- failed PostgreSQL pods are recreated
- scheduled backup configuration points to MinIO
- recovery manifests remain available for isolated restore testing

---

## Summary

Week 10 added local TLS support for Guacamole and Keycloak and validated the
final authentication and database flow before submission. The setup supports
HTTPS for local ingress access with self-signed certificates, while production
would require trusted certificates and stricter HTTPS enforcement.

---

# Current Deployment Summary

The current deployment uses:

| Area | Current implementation |
|---|---|
| PostgreSQL | 3-instance CloudNativePG cluster |
| PostgreSQL endpoint | `postgres-cluster-rw.db.svc.cluster.local` |
| Backups | CNPG backups to MinIO |
| Recovery | isolated `postgres-recovery` cluster |
| Keycloak | Debian 13 custom image, production mode |
| Keycloak clustering | Infinispan with `jdbc-ping` |
| Keycloak HPA | min 2, max 5, CPU target 80% |
| Keycloak ingress TLS | Optional local self-signed TLS through `keycloak-tls-secret` |
| Guacamole auth | OIDC through Keycloak |
| User provisioning | continuous `user-sync` Deployment |
| Desktop home | NFS-backed RWX PVC mounted at `/home` |
| Custom images | explicit version tags |

---

# Final Notes

The deployment evolved from simple single-pod components to a more resilient
Kubernetes setup.

The final version supports:

- centralized authentication
- high-availability PostgreSQL
- high-availability Keycloak
- automatic user provisioning
- persistent desktop home directories
- automated backups
- isolated restore testing
- Debian 13 based custom images
