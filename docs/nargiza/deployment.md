# Deployment

## Overview

This document describes how the authentication and database layer will be deployed and integrated into the Kubernetes system.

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