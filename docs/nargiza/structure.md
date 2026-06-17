# Structure

## Overview

This document describes how the authentication and database layer is organized within the system and how it integrates into the overall architecture.

---

# Structure Design (Week 1)

## Components

The authentication and database layer consists of:

- **Keycloak** — authentication and access control
- **PostgreSQL** — persistent data storage

---

## Namespace Mapping

Each component is deployed in a dedicated Kubernetes namespace:

- `auth` → Keycloak
- `db` → PostgreSQL

This separation improves organization, security, and maintainability.

---

## Role in System Architecture

This layer is responsible for:

- user authentication
- persistent data storage
- maintaining a consistent system state

Other components rely on this layer for identity verification and data access.

---

## Summary (Week 1)

In Week 1, the structure and responsibilities of the authentication and database layer were defined.  
The interaction between components and their role in the distributed system were established.

---

# PostgreSQL Structure (Week 2)

## Directory Implementation

The PostgreSQL deployment is located in:

- `k8s/db/postgres/`

---

## Implemented Resources

The following Kubernetes resources are used:

- `deployment.yaml` — manages the PostgreSQL container
- `service.yaml` — enables internal communication
- `secret.yaml` — stores credentials securely
- `configmap.yaml` — provides configuration values

---

## Resource Interaction

- **Deployment** creates and maintains the database pod
- **Secret** provides credentials
- **ConfigMap** provides configuration
- **Service** exposes PostgreSQL via DNS (`postgres-service`)

---

## Verification

The setup was verified by:

- confirming the pod is in `Running` state
- confirming service accessibility via DNS
- successfully connecting to the database

---

## Summary (Week 2)

In Week 2, PostgreSQL was deployed and validated inside the Kubernetes cluster.  
The database is now operational and ready for use.

---

# Database Structure and Stored Data (Week 3)

## Data Model

The database schema consists of two main tables:

- `app_users`
- `connection_config`

---

## app_users Table

This table stores application-level user data.

Stored fields:

- `id` — unique identifier
- `username` — unique username
- `email` — unique email address
- `role` — user role (`admin`, `user`)
- `created_at` — creation timestamp

This table represents user-related data used by the system.

---

## connection_config Table

This table stores remote desktop connection configuration.

Stored fields:

- `id` — unique identifier
- `user_id` — reference to user
- `desktop_name` — name of connection
- `protocol` — connection protocol (`RDP`, `SSH`, `VNC`)  
  (restricted by ENUM `protocol_type`)
- `target_host` — internal service or host
- `target_port` — connection port

This table enables storage of user-specific configuration data.

---

## Relationship Between Tables

The `connection_config` table references `app_users`:

- `connection_config.user_id → app_users.id`

The relationship uses `ON DELETE CASCADE`, meaning:

- when a user is deleted
- all related connection configurations are automatically removed

This ensures referential integrity of stored data.

---

## Data Integrity

The schema enforces data correctness using:

- **PRIMARY KEY** — unique identification
- **FOREIGN KEY** — table relationships
- **UNIQUE constraints** — prevent duplicate usernames and emails
- **CHECK constraints**:
    - basic email format validation (`LIKE '%@%'`)
    - allowed roles (`admin`, `user`)
    - non-empty values
    - valid port range (1–65535)
- **ENUM type** — restricts allowed protocol values (`RDP`, `SSH`, `VNC`)

---

## ENUM Usage

A custom ENUM type is used:

- `protocol_type` → (`RDP`, `SSH`, `VNC`)

This ensures that only valid and predefined protocol values can be stored, improving data consistency and preventing invalid input.

---

## Why Persistence Is Required

Containers in Kubernetes are ephemeral, meaning they can be restarted or recreated at any time.

Without persistent storage, all data would be lost after a restart.

PostgreSQL ensures that structured data is stored reliably and remains available.

In later stages, Persistent Volume Claims (PVC) will be used to ensure durability across restarts and failures.

---

## Role of the Database in the System

The database supports the identity and persistence layer by:

- storing user-related data
- storing configuration data
- enabling a consistent system state across services

It prepares the system for integration with Keycloak and other components.

---

## Summary (Week 3)

In Week 3, the database schema was implemented and documented.  
The data model defines tables, relationships, and constraints, ensuring data consistency and usability.

This establishes a functional persistence layer for the system.

---

# Authentication Structure (Week 4)

## Overview

This section describes the authentication structure configured with Keycloak.

Keycloak acts as the centralized identity provider for the system. It manages users, roles, and authentication sessions.

---

## Realm

A dedicated realm was created:

- `group7`

The realm separates project-specific users and roles from the default Keycloak `master` realm.

---

## Roles

The following basic roles were configured:

- `admin`
- `user`

The `admin` role represents users with administrative privileges.  
The `user` role represents standard users.

---

## Users

The following users were created for validation:

- `nargiza`
- `zhanetta`
- `altynai`
- `faby`
- `mounir`

Each user has login credentials configured in Keycloak.

---

## Role Assignment

The users were assigned roles as follows:

- `nargiza` → `admin`
- `zhanetta` → `admin`
- `altynai` → `user`
- `faby` → `user`
- `mounir` → `admin`

This provides a basic role model for future authorization and integration with other system components.

---

## Authentication Flow

The high-level authentication flow is:

User → Keycloak → authenticated session/token

Keycloak verifies user credentials and creates an authenticated session after successful login.

Other services can later use this authentication result to verify the user identity without handling user passwords directly.

---

## Authentication vs Authorization

Authentication verifies who the user is.

Authorization defines what the authenticated user is allowed to access.

In this project, Keycloak provides the foundation for both concepts by managing users, roles, and sessions.

---

## Summary (Week 4)

In Week 4, the authentication structure was configured using Keycloak.

A project-specific realm, basic roles, and multiple users were created. This prepares the system for centralized authentication and later integration with Guacamole.

---

# Authentication Integration Structure (Week 5)

## Overview

In Week 5, the authentication structure was extended by integrating Keycloak with the Guacamole layer using OpenID Connect (OIDC).

This enables centralized authentication across the system and removes the need for local user management within Guacamole.

---

## Updated Authentication Flow

The authentication flow is extended as follows:

`User → Guacamole → Keycloak → Token → Guacamole → Desktop`

1. The user accesses Guacamole
2. Guacamole redirects the user to Keycloak
3. Keycloak authenticates the user
4. A token is returned to Guacamole
5. Guacamole validates the token
6. The user gains access to the system

---

## Role of Components

### Keycloak

- Acts as centralized identity provider
- Manages users, roles, and authentication sessions
- Issues authentication tokens

### Guacamole

- Delegates authentication to Keycloak
- Does not store user credentials locally
- Uses authentication result to grant access

---

## Centralized Authentication Concept

Authentication is handled by a single component (Keycloak) instead of being distributed across multiple services.

This provides:

- improved security (no password duplication)
- simplified user management
- consistent authentication across the system

---

## Interaction with Other Components

- Guacamole relies on Keycloak for authentication
- Backend services trust the authenticated session
- PostgreSQL stores identity-related data through Keycloak

---

## Summary (Week 5)

In Week 5, the authentication structure was extended to support centralized authentication using Keycloak and OpenID Connect.

The system now separates authentication from application logic, improving scalability, maintainability, and security.

---

# High-Availability Database Structure (Week 7)

## Overview

In Week 7, the database layer was restructured to support high availability using the **CloudNativePG (CNPG)** operator.

The previous single-pod PostgreSQL deployment was replaced with a managed 3-instance cluster, satisfying the assignment requirement for a high-availability database layer.

---

## Updated Directory Structure

The PostgreSQL deployment files are located in:

- `k8s/db/postgres/`

The following files were added:

| File | Description |
|---|---|
| `cnpg-cluster.yaml` | Defines the 3-instance CloudNativePG Cluster resource |
| `cnpg-secret.yaml` | Credentials in `kubernetes.io/basic-auth` format required by CNPG |

The previous `deployment.yaml`, `pvc.yaml`, and `service.yaml` are replaced by the CNPG Cluster resource, which manages pods, replication, and storage automatically.

---

## Cluster Architecture

The CNPG cluster consists of three instances:

- **1 primary** — handles all read and write operations
- **2 replicas** — receive streaming replication from the primary; promoted automatically on failure

The operator continuously monitors cluster health and performs automatic failover without manual intervention.

---

## Databases

Both required databases are hosted within the same CNPG cluster:

| Database | Used by |
|---|---|
| `postgres_db` | Keycloak (authentication data) + custom application schema |
| `guacamole_db` | Guacamole (connections, permissions, session history) |

`guacamole_db` is created automatically during cluster bootstrap via `postInitSQL`.

---

## Service Endpoints

The CNPG operator automatically creates the following internal services:

| Service | DNS | Purpose |
|---|---|---|
| Read-write | `postgres-cluster-rw.db.svc.cluster.local` | Used by all components for writes |
| Read-only | `postgres-cluster-ro.db.svc.cluster.local` | Available for read-only workloads |

All components (Keycloak, Guacamole) connect to the read-write endpoint.

---

## Updated Component Connections

| Component | Previous hostname | Updated hostname |
|---|---|---|
| Keycloak | `postgres-service.db.svc.cluster.local` | `postgres-cluster-rw.db.svc.cluster.local` |
| Guacamole | `postgres-service.db.svc.cluster.local` | `postgres-cluster-rw.db.svc.cluster.local` |

---

## Persistence

Each CNPG instance has its own Persistent Volume Claim (1Gi) managed automatically by the operator.

Data is stored on persistent volumes and survives pod restarts, failovers, and cluster rescheduling.

---

## Summary (Week 7)

In Week 7, the database layer was migrated from a single-pod deployment to a 3-instance high-availability cluster using CloudNativePG.

The new structure provides automatic failover, streaming replication, and persistent storage managed entirely by the CNPG operator. Both Keycloak and Guacamole were updated to use the new service endpoint.

This satisfies the assignment requirement for a high-availability database layer and improves the overall resilience of the system.

___

# Keycloak High-Availability Structure

## Overview

the Keycloak deployment was restructured to support high availability with automatic scaling and distributed session caching.

---

## Updated Directory Structure

The following files were added or updated in `k8s/auth/keycloak/`:

| File | Description |
|---|---|
| `keycloak-deployment.yaml` | Updated to production mode with clustering configuration |
| `keycloak-hpa.yaml` | HorizontalPodAutoscaler, headless Service, ServiceAccount, Role, RoleBinding |
| `keycloak-ingress.yaml` | Updated with sticky session annotations |

---

## Cluster Architecture

Multiple Keycloak instances share session state using **Infinispan** distributed caching with JGroups DNS-based discovery.

- A headless Service (`keycloak-headless`) allows pods to discover each other via DNS
- Session data is replicated across all Keycloak instances
- Users are not logged out when requests are routed to a different pod

---

## Scaling

A HorizontalPodAutoscaler manages the number of Keycloak replicas:

| Setting | Value |
|---|---|
| Minimum replicas | 2 |
| Maximum replicas | 3 |
| Scale trigger | CPU utilization above 70% |

---

## RBAC

A dedicated ServiceAccount (`keycloak-sa`) with a Role and RoleBinding grants Keycloak read access to pod resources in the `auth` namespace, which is required for JGroups to discover cluster members.

---

## Sticky Sessions

The Ingress was updated with sticky session routing to ensure each user session is consistently handled by the same Keycloak pod, preventing authentication redirects.

---

## Summary

Keycloak was upgraded to a high-availability deployment with automatic scaling between 2 and 3 replicas, distributed session caching, and sticky session routing. The system can now handle increased authentication load without service interruption.

___

# User Synchronization Structure

## Overview

A user synchronization component was added to automatically provision users
from Keycloak into Guacamole and all desktop pods.

Two iterations were implemented: a CronJob and a replacement Deployment with a
custom Docker image.

---

## CronJob Implementation

The CronJob is defined in:

- `k8s/auth/keycloak/user-sync.yaml` — CronJob and RBAC resources

The CronJob runs every minute in the `auth` namespace using the `alpine:3.19`
image. Required tools are installed at container startup on each run.

---

## Custom User-Sync Service

The CronJob was replaced with a continuously running Deployment using a custom
Docker image.

Directory structure:
```
backend/user-sync/

├── Dockerfile       # custom image with pre-installed tools

└── sync.sh          # synchronization script
k8s/auth/

├── user-sync-deployment.yaml   # Deployment in auth namespace

└── user-sync-rbac.yaml         # ServiceAccount, Role, RoleBinding
```

---

## RBAC Structure

| Resource | Namespace | Purpose |
|---|---|---|
| `ServiceAccount` (user-sync-sa) | `auth` | Identity for the sync pod |
| `Role` (desktop-pod-exec) | `backend` | Grants pod list and exec permissions |
| `RoleBinding` (user-sync-pod-exec) | `backend` | Binds ServiceAccount to Role |

The cross-namespace binding allows the sync pod in `auth` to exec into desktop
pods in `backend`.

---

## Summary

The user-sync component provisions Keycloak users into Guacamole and desktop
pods automatically. The final implementation uses a custom Docker image with
pre-installed tools, running as a continuous Deployment with a 30-second sync
interval.

---

# Desktop Persistent Home Directory Structure

## Overview

A Persistent Volume Claim was added to the desktop layer to persist user home
directories across pod restarts and across multiple replicas.

---

## Directory Structure
```yaml
k8s/backend/

├── desktop-deployment.yaml   # updated with volume mount

└── desktop-home-pvc.yaml     # 5Gi PVC for /home
```

---

## PVC Configuration

| Property | Value |
|---|---|
| Name | `desktop-home-pvc` |
| Namespace | `backend` |
| Access Mode | `ReadWriteOnce` |
| Storage | `5Gi` |

---

## Volume Mount

The PVC is mounted at `/home` in every desktop container. Since all desktop
pods run on the same node in the kind cluster, a `ReadWriteOnce` volume is
accessible by all replicas simultaneously.

---

## Summary

User home directories are stored on a persistent volume independent of the
container lifecycle. Files survive pod restarts and are consistent across all
desktop pod replicas.

___

# PostgreSQL Backup Structure (Week 8)

## Overview

Automated backups were implemented using MinIO as an S3-compatible object store
running inside the cluster. The CloudNativePG operator writes backups to MinIO
via the Barman tooling built into CNPG.

---

## Directory Structure

```yaml
k8s/db/

├── minio/

│   ├── minio-secret.yaml        # MinIO credentials (ACCESS_KEY, SECRET_KEY)

│   ├── minio-pvc.yaml           # 5Gi PVC for MinIO data

│   ├── minio-deployment.yaml    # MinIO server deployment

│   ├── minio-service.yaml       # ClusterIP on port 9000

│   └── minio-init-job.yaml      # Job: creates cnpg-backup bucket

└── postgres/

├── cnpg-cluster.yaml        # updated with barmanObjectStore backup section

└── cnpg-scheduled-backup.yaml  # ScheduledBackup: daily at 02:00
```

---

## Component Roles

| Resource | Purpose |
|---|---|
| `minio-deployment` | S3-compatible object store running in `db` namespace |
| `minio-service` | Exposes MinIO at `minio-service.db.svc.cluster.local:9000` |
| `minio-init-job` | Creates the `cnpg-backup` bucket on first deployment |
| `cnpg-cluster.yaml` (backup section) | Configures CNPG to write backups to MinIO |
| `cnpg-scheduled-backup.yaml` | Triggers daily backups at 02:00, retains 7 days |

---

## Backup Configuration

The backup section in `cnpg-cluster.yaml`:

- **Destination:** `s3://cnpg-backup/`
- **Endpoint:** `http://minio-service.db.svc.cluster.local:9000`
- **Credentials:** from `minio-secret`
- **Retention:** 7 days

---

## Summary

MinIO provides an in-cluster S3-compatible backup target. CNPG writes a full
backup daily at 02:00 and archives WAL files continuously. This adds a second
layer of protection alongside 3-instance replication.