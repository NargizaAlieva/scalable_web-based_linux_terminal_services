# Deployment

## Overview

This document describes how the authentication and database layer will be deployed and integrated into the Kubernetes system.

> **Current implementation:** Use the root `README.md`,
> `k8s/kustomization.yaml`, and `scripts/setup/init-guacamole-db.sh` for deployment.
> Earlier week sections document historical designs and may reference archived
> single-instance PostgreSQL resources.

---

# Concept and Design (Week 1)

## Components

The authentication and database layer is composed of the following core components:

- **Keycloak** — responsible for authentication and access control
- **PostgreSQL** — responsible for persistent data storage

---

## Namespace Usage

The components are deployed in dedicated Kubernetes namespaces:

- `auth` → Keycloak
- `db` → PostgreSQL

This separation enhances security, simplifies management, and allows independent scaling of system components.

---

## Deployment Concept

Each component will be deployed using:

- **Deployments** are used to manage containerized applications
- **Services** provide stable internal endpoints for communication

Services communicate using Kubernetes DNS rather than fixed IP addresses.

---

## Integration in System Architecture

The authentication and database layer interacts with other components as follows:

User → Keycloak → Guacamole → Desktop Backend  
Keycloak ↔ PostgreSQL  
Guacamole ↔ PostgreSQL

Keycloak authenticates users and controls access.  
PostgreSQL stores user data, authentication-related information, and system configuration required by the platform.

---

## Persistence Strategy

PostgreSQL requires persistent storage to ensure data durability.

This will be implemented using Persistent Volume Claims (PVC), allowing data to survive container restarts.

---

## Summary (Week 1)

In Week 1, the authentication and database layer was designed as part of the overall system architecture. The responsibilities of Keycloak and PostgreSQL, their interaction with other components, and the Kubernetes-based deployment strategy were defined. Additionally, the need for persistent storage was identified.

This design phase provides the foundation for the implementation carried out in subsequent weeks.

---

# PostgreSQL Deployment and Implementation (Week 2)

## Deployment Configuration

PostgreSQL was deployed using a Kubernetes Deployment with the following configuration:

- **Image:** `postgres:16`
- **Replicas:** `1`
- **Container Port:** `5432`
- **Resource Limits:** configured for CPU and memory

Sensitive configuration values are injected via environment variables sourced from Kubernetes Secrets.

---

## Configuration Management

## Secret

A Secret is used to store sensitive data:

- `POSTGRES_DB`
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`

This avoids hardcoding credentials in the deployment.

## ConfigMap

A ConfigMap is used for non-sensitive configuration:

- `POSTGRES_PORT`

---

## Service Configuration

An internal Kubernetes Service is created:

- **Name:** `postgres-service`
- **Type:** `ClusterIP`
- **Port:** `5432`

The service is accessible within the cluster via its DNS name:

- `postgres-service`

---

## Connectivity Verification


To validate the deployment, internal connectivity was tested using a temporary client container within the cluster.

The PostgreSQL instance was successfully accessed via the service name, confirming correct service configuration and proper DNS-based service discovery.

---

## Summary (Week 2)

In Week 2, PostgreSQL was successfully deployed and integrated into the Kubernetes cluster. The implementation includes secure credential management using Secrets, flexible configuration via ConfigMaps, and verified internal connectivity through a ClusterIP service.

This establishes a stable and functional database layer, ready for integration with authentication and backend components in the following phases.

---

# Keycloak Deployment and Implementation (Week 4)

## Deployment Configuration

Keycloak was deployed using a Kubernetes Deployment with the following configuration:

- **Image:** `quay.io/keycloak/keycloak:26.0`
- **Replicas:** `1`
- **Container Port:** `8080`
- **Mode:** development mode (`start-dev`)

Sensitive configuration values such as admin credentials and database access are provided via Kubernetes Secrets.

---

## Database Integration

Keycloak is configured to use PostgreSQL as its external database.

The connection is established using:

- **Host:** `postgres-service.db.svc.cluster.local`
- **Database:** `postgres_db`
- **Credentials:** provided via Secret

This enables persistent storage of authentication data, including users, roles, and sessions.

---

## Service Configuration

A Kubernetes Service is created to expose Keycloak internally:

- **Name:** `keycloak-service`
- **Type:** `ClusterIP`
- **Port:** `8080`

The service provides a stable internal endpoint:
`keycloak-service.auth.svc.cluster.local`

This allows other components in the cluster to communicate with Keycloak using DNS-based service discovery.

---

## Summary (Week 4)

In Week 4, Keycloak was successfully deployed and integrated with PostgreSQL.

The authentication service is operational and accessible within the cluster, providing a centralized identity provider for the system.

---

# Keycloak–Guacamole Integration (Week 5)

## Overview

In Week 5, the authentication layer was integrated with the Guacamole system using **OpenID Connect (OIDC)**.

The goal of this integration is to enable **centralized authentication**, where all users authenticate through Keycloak instead of using local credentials within Guacamole.

---

## Keycloak Client Configuration

To allow communication between Guacamole and Keycloak, a client named `guacamole` was created in Keycloak.

This client represents Guacamole as an application within the Keycloak identity system.

The client is configured with:

- Valid Redirect URI: `http://localhost:8081/guacamole/*`
- Web Origin: `http://localhost:8081`
- Authentication Flow: OpenID Connect (standard flow)

This ensures that users are redirected back to Guacamole after successful authentication.

---

## Guacamole Configuration

The Guacamole deployment was extended with OpenID configuration parameters:

- `OPENID_ENABLED` — enables OIDC authentication
- `OPENID_CLIENT_ID` — identifies the Guacamole client
- `OPENID_CLIENT_SECRET` — used for secure communication
- `OPENID_AUTHORIZATION_ENDPOINT` — handles login requests
- `OPENID_JWKS_ENDPOINT` — used for token validation
- `OPENID_ISSUER` — defines the identity provider
- `OPENID_REDIRECT_URI` — defines the return URL after login
- `OPENID_USERNAME_CLAIM_TYPE` — maps the username from the token

During development:
- Browser communication uses `localhost`
- Internal communication uses Kubernetes DNS

---

## Authentication Flow

The authentication process follows this sequence:

`User → Guacamole → Keycloak → Token → Guacamole`

1. The user accesses Guacamole via browser
2. Guacamole redirects the user to Keycloak
3. The user enters credentials
4. Keycloak authenticates the user
5. A token is returned to Guacamole
6. Guacamole validates the token and grants access

---

## Validation

The integration was tested with multiple users:

- User **nargiza** successfully logged in via Keycloak
- User **altynai** successfully logged in independently
- Invalid login attempts are rejected
- Sessions are handled separately per user

### Result

- Only authenticated users can access the system
- Centralized authentication works correctly
- Multi-user login is supported

---

## Automatic Realm Import and Reproducibility

To ensure reproducibility after clean redeployment, the Keycloak realm configuration was exported and integrated into the Kubernetes deployment process.

The exported realm configuration is stored in:

- `k8s/auth/keycloak/realm-export/group7-realm.json`

The configuration includes:

- the `group7` realm
- roles
- the `guacamole` OpenID client configuration

The realm file is mounted into the Keycloak container using a Kubernetes ConfigMap.

Keycloak is started with:

```yaml
args:
  - start-dev
  - --import-realm
```

During startup, Keycloak automatically imports the realm configuration from:

`/opt/keycloak/data/import/group7-realm.json`

This allows the authentication system to be restored automatically after redeployment without manually recreating the realm or client configuration.

Redeployment Validation

A clean redeployment test was performed by recreating the Keycloak deployment and ConfigMap from the GitLab manifests.

The validation confirmed that:

- the group7 realm is restored automatically
- the guacamole client configuration is restored
- Keycloak starts successfully after redeployment

This improves deployment reproducibility and ensures that the authentication setup can be consistently recreated across different environments.

---

## Summary (Week 5)

In Week 5, Keycloak was successfully integrated with Guacamole using OpenID Connect.

This enables centralized authentication across the system and removes the need for local user management in Guacamole.

The system now supports secure multi-user access and provides a scalable authentication solution for the platform.

---

# PostgreSQL Persistence with PVC (Week 6)

## Overview

In Week 6, persistent storage was configured for PostgreSQL using a Kubernetes Persistent Volume Claim (PVC).

The goal of this step is to ensure that authentication data stored by Keycloak remains available even if the PostgreSQL pod is restarted or recreated.

---

## Persistent Volume Claim

A Persistent Volume Claim was created for PostgreSQL:

- **Name:** `postgres-pvc`
- **Namespace:** `db`
- **Access Mode:** `ReadWriteOnce`
- **Requested Storage:** `1Gi`

The PVC provides persistent storage that is independent from the lifecycle of the PostgreSQL pod.

---

## Deployment Integration

The PostgreSQL deployment was updated to attach the PVC as a volume.

The volume is mounted inside the container at:

```text
/var/lib/postgresql/data
```

The PGDATA environment variable is configured as:

```text
/var/lib/postgresql/data/pgdata
```

This ensures that PostgreSQL stores its database files inside the persistent volume.

---

## Resource Configuration

Resource requests and limits were configured for PostgreSQL:

- CPU request: 100m
- Memory request: 128Mi
- CPU limit: 500m
- Memory limit: 512Mi

This improves runtime stability and prevents the database pod from consuming excessive cluster resources.

---

## Persistence Validation

Persistence was validated by checking Keycloak data stored in PostgreSQL.

The validation included:

1. verifying that the group7 realm exists in the database
2. verifying that Keycloak users exist in the user_entity table
3. restarting the PostgreSQL pod
4. checking that the same data still exists after restart

This confirms that Keycloak authentication data survives PostgreSQL pod recreation.

---

## Summary (Week 6)

In Week 6, persistent storage was successfully configured for PostgreSQL using a PVC.

The database now stores Keycloak authentication data on persistent storage instead of only inside the container filesystem.

This ensures data durability and supports reliable recovery after pod restarts.

---

# High-Availability PostgreSQL with CloudNativePG (Week 7)

## Overview

In Week 7, the single-instance PostgreSQL deployment was replaced with a high-availability cluster using the **CloudNativePG (CNPG)** operator.

The assignment requires a high-availability database layer. A single-pod PostgreSQL deployment does not satisfy this requirement, as it represents a single point of failure. CloudNativePG provides automatic failover, replication, and health management natively within Kubernetes.

---

## CloudNativePG Operator Installation

The CNPG operator was installed into the cluster using the official release manifest:

```bash
kubectl apply -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.23/releases/cnpg-1.23.0.yaml --server-side
```

The `--server-side` flag is required due to the size of the CNPG CRD annotations, which exceed the client-side apply limit.

The operator runs in the `cnpg-system` namespace and manages all `Cluster` resources across the cluster.

---

## Cluster Configuration

The PostgreSQL cluster is defined as a `Cluster` custom resource in `k8s/db/postgres/cnpg-cluster.yaml`.

Key configuration:

- **Instances:** `3` (1 primary + 2 read replicas)
- **Storage:** `1Gi` per instance (managed by CNPG via PVCs)
- **Bootstrap:** initializes `postgres_db` as the primary database; `guacamole_db` is created via `postInitSQL`
- **Superuser secret:** provided via a separate `kubernetes.io/basic-auth` Secret

Both databases (`postgres_db` and `guacamole_db`) are hosted within the same cluster, eliminating the need for a separate database deployment for Guacamole.

---

## Secret Format

CloudNativePG requires credentials to be stored as `kubernetes.io/basic-auth` type Secrets, not the standard `Opaque` type used previously.

Two secrets are created in `k8s/db/postgres/cnpg-secret.yaml`:

- `postgres-app-secret` — application user credentials (`postgres_user`)
- `postgres-superuser-secret` — superuser credentials (`postgres`)

---

## Service Endpoints

After the CNPG cluster is created, the operator automatically provisions the following internal services:

| Service | DNS | Purpose |
|---|---|---|
| Read-write (primary) | `postgres-cluster-rw.db.svc.cluster.local` | Used by Keycloak and Guacamole for all writes |
| Read-only (replicas) | `postgres-cluster-ro.db.svc.cluster.local` | Available for read-only workloads |

All components that previously used `postgres-service.db.svc.cluster.local` were updated to use `postgres-cluster-rw.db.svc.cluster.local`.

---

## Component Updates

The following deployments were updated to point to the new CNPG service:

**Keycloak** (`k8s/auth/keycloak/deployment.yaml`):
```yaml
- name: KC_DB_URL_HOST
  value: postgres-cluster-rw.db.svc.cluster.local
```

**Guacamole** (`k8s/backend/guacamole/guacamole-deployment.yaml`):
```yaml
- name: POSTGRESQL_HOSTNAME
  value: postgres-cluster-rw.db.svc.cluster.local
```

Both deployments were restarted after updating the hostname to apply the new configuration.

---

## Database Schema Initialization

After the cluster reached a healthy state, the required database schemas were applied manually:

**Guacamole schema** applied to `guacamole_db`:
```bash
Get-Content sql/guacamole-initdb.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db"
```

**Custom application schema** applied to `postgres_db`:
```bash
Get-Content sql/init.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db"
```

The `-h 127.0.0.1` flag is required to force TCP authentication instead of Unix socket peer authentication inside the pod.

---

## High-Availability Validation

The HA behaviour of the cluster was validated by simulating pod failures.

**Replica failure test:**

The pod `postgres-cluster-2` was deleted. The CNPG operator automatically recreated the pod within approximately 30 seconds. The cluster remained operational throughout.

**Primary failover test:**

The primary pod was deleted. The CNPG operator automatically promoted one of the replicas to primary. The cluster status was verified using:

```bash
kubectl get cluster postgres-cluster -n db
```

Result: `Cluster in healthy state`, `INSTANCES: 3`, `READY: 3`.

**Persistence validation:**

A test record was inserted into `app_users` before deleting the primary pod. After the cluster recovered, the record was confirmed to still exist, verifying that data stored in CNPG-managed PVCs survives pod restarts and failovers.

---

## Summary (Week 7)

In Week 7, the PostgreSQL deployment was migrated from a single-pod deployment to a 3-instance high-availability cluster using CloudNativePG.

The cluster provides automatic failover, streaming replication, and persistent storage managed entirely by the CNPG operator. Both the Keycloak and Guacamole database connections were updated to use the new CNPG service endpoint.

This satisfies the assignment requirement for a high-availability database layer and significantly improves the reliability and resilience of the system.

---

# Keycloak High-Availability Scaling

## Overview

Keycloak was upgraded from a single-instance development deployment to a production-ready high-availability configuration with horizontal scaling.

---

## Production Mode

Keycloak was switched from `start-dev` to `start` mode, which enables production-grade optimizations including caching, TLS handling, and cluster communication.

---

## Cluster Configuration

Keycloak uses **Infinispan** as its distributed cache, configured with Kubernetes-native JGroups DNS discovery:

- `KC_CACHE=ispn` — enables Infinispan distributed caching
- `KC_CACHE_STACK=kubernetes` — uses Kubernetes DNS for cluster member discovery
- A headless Service (`keycloak-headless`) exposes port `7800` for JGroups communication between pods

This allows multiple Keycloak instances to share session data, ensuring users are not logged out when requests are routed to different pods.

---

## Horizontal Pod Autoscaler

A HorizontalPodAutoscaler was configured for the Keycloak Deployment:

- **Minimum replicas:** `2`
- **Maximum replicas:** `3`
- **Scale trigger:** CPU utilization above `70%`

The `replicas` field was removed from the Deployment, delegating replica management entirely to the HPA.

---

## RBAC and ServiceAccount

A dedicated `ServiceAccount` (`keycloak-sa`) was created for Keycloak, with a `Role` and `RoleBinding` granting read access to pod resources in the `auth` namespace. This allows JGroups to discover cluster members via the Kubernetes API.

---

## Proxy Configuration

The deprecated `KC_PROXY=edge` was replaced with:

- `KC_PROXY_HEADERS=xforwarded` — correctly handles `X-Forwarded-*` headers from the Nginx Ingress

---

## Sticky Sessions

The Keycloak Ingress was updated with sticky session annotations to ensure users remain on the same Keycloak pod during a session:

- Cookie name: `KEYCLOAK_ROUTE`
- `proxy-buffer-size: 128k` — prevents header truncation for large OIDC tokens

---

## Summary

Keycloak was upgraded to a production-ready HA deployment with automatic scaling, distributed session caching, and proper proxy header handling. The system can now scale between 2 and 3 replicas based on CPU load while maintaining session consistency across all instances.

___

# User Synchronization — CronJob Implementation (Week 8)

## Overview

A CronJob was implemented to automatically synchronize users from Keycloak into
Guacamole and all desktop pods.

The CronJob runs every minute and ensures that users created in Keycloak are
provisioned into the system without manual intervention.

---

## How It Works

Each time the CronJob runs, it performs the following steps:

1. Fetches an admin token from Keycloak
2. Retrieves all users from the `group7` realm
3. Inserts each user into the Guacamole database (`guacamole_entity` table)
4. Creates a Linux system user in every running desktop pod via `kubectl exec`

---

## CronJob Configuration

- **Schedule:** every minute (`* * * * *`)
- **Concurrency policy:** `Forbid` — prevents overlapping executions
- **Restart policy:** `OnFailure`
- **Deadline:** 90 seconds per job run
- **Image:** `alpine:3.19`
- **Namespace:** `auth`

Tools required for synchronization (`curl`, `jq`, `postgresql-client`,
`kubectl`) are installed at container startup using `apk`.

---

## RBAC Configuration

A dedicated `ServiceAccount` (`user-sync-sa`) was created in the `auth`
namespace.

A `Role` in the `backend` namespace grants the following permissions:

- `get`, `list` on `pods`
- `create` on `pods/exec`

A `RoleBinding` connects the `ServiceAccount` from `auth` to the `Role` in
`backend`, allowing the CronJob to exec into desktop pods across namespaces.

---

## Limitations

The CronJob approach has the following limitations:

- Tools are installed on every run, increasing startup time by several seconds
- There is a delay of up to one minute before new users are provisioned
- If a job exceeds 90 seconds, it is terminated

These limitations led to replacing the CronJob with a dedicated user-sync
service in the next iteration.

---

# Custom User-Sync Service

## Overview

The CronJob was replaced with a continuously running Deployment using a custom
Docker image to address the limitations of the previous approach.

---

## Docker Image

A custom Docker image is built from `backend/user-sync/Dockerfile`:

- **Base image:** `alpine:3.19`
- **Pre-installed tools:** `curl`, `jq`, `postgresql-client`, `bash`, `kubectl`

Tools are baked into the image at build time, resulting in faster startup and
more reliable execution compared to installing them at container runtime.

---

## Synchronization Logic

The sync script (`backend/user-sync/sync.sh`) runs as a continuous loop every
30 seconds:

1. Fetches an admin token from Keycloak
2. Retrieves all users from the `group7` realm
3. Inserts each user into the Guacamole database (`guacamole_entity` table)
4. Creates a Linux system user in every running desktop pod via `kubectl exec`

Invalid usernames are skipped. Each step includes error handling and logging.

---

## Deployment

The service runs as a single-replica Deployment in the `auth` namespace:

- **Image:** `user-sync:latest` with `imagePullPolicy: IfNotPresent`
- **Credentials:** injected from `keycloak-secret` and `guacamole-db-secret`
- **ServiceAccount:** `user-sync-sa` with RBAC permissions to list pods and
  exec into them in the `backend` namespace

---

## Build and Load

```bash
docker build -t user-sync:latest backend/user-sync/
kind load docker-image user-sync:latest --name group7-cluster
kubectl apply -f k8s/auth/user-sync-rbac.yaml
kubectl apply -f k8s/auth/user-sync-deployment.yaml
```

---

## Summary

The custom user-sync service replaces the CronJob with a lightweight,
continuously running container. Users created in Keycloak are automatically
provisioned into Guacamole and all desktop pods within 30 seconds.

___

# Desktop Persistent Home Directory

## Overview

A Persistent Volume Claim was added to the desktop deployment to ensure that
user home directories survive pod restarts and remain consistent across
multiple desktop pods.

---

## Persistent Volume Claim

A PVC was created for the desktop home directory:

- **Name:** `desktop-home-pvc`
- **Namespace:** `backend`
- **Access Mode:** `ReadWriteOnce`
- **Requested Storage:** `5Gi`

---

## Deployment Integration

The PVC is mounted into every desktop container at `/home`:

```yaml
volumeMounts:
  - name: home
    mountPath: /home
volumes:
  - name: home
    persistentVolumeClaim:
      claimName: desktop-home-pvc
```

Since all desktop pods run on the same node in the kind cluster, a
`ReadWriteOnce` PVC is accessible by all replicas simultaneously.

---

## Validation

The persistence was validated by logging in as a user, creating a file in the
home directory, and verifying that the file remained visible after reconnecting
from a different browser session. Files created by one session were immediately
visible in all other sessions sharing the same pod.

---

## Summary

User home directories are now stored on a persistent volume independent of the
container lifecycle. Files created during a session survive pod restarts and
are consistent across all desktop pod replicas.

___

# PostgreSQL Backup with MinIO

## Overview

Automated PostgreSQL backups were configured using MinIO as S3-compatible
object storage and the CloudNativePG built-in backup mechanism.

---

## MinIO Deployment

MinIO was deployed in the `db` namespace as an S3-compatible object store:

- **Name:** `minio-deployment`
- **Port:** `9000`
- **Storage:** `5Gi` PVC
- **Credentials:** stored in `minio-secret`

A Job (`minio-init`) automatically creates the `cnpg-backup` bucket on first
deployment.

---

## CNPG Backup Configuration

The CloudNativePG cluster was updated with a `backup` section pointing to
MinIO:

- **Destination:** `s3://cnpg-backup/`
- **Endpoint:** `http://minio-service.db.svc.cluster.local:9000`
- **Retention policy:** `7d`

---

## Scheduled Backup

A `ScheduledBackup` resource runs a full backup every day at 02:00:

- **Schedule:** `0 2 * * *`
- **Immediate:** first backup runs immediately on apply

---

## Summary

PostgreSQL data is automatically backed up daily to MinIO. Backups are
retained for 7 days and managed entirely by the CloudNativePG operator.
