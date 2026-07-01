# Authentication Structure

## Overview

This document describes the authentication structure of the project.

The authentication layer is based on Keycloak. Keycloak runs in the `auth`
namespace and is used as the central identity provider for the system. It manages
users, roles, login sessions, and the authentication flow for Guacamole and the
desktop access layer.

Guacamole does not manage passwords itself. Instead, users log in through
Keycloak by using OpenID Connect (OIDC).

---

# Keycloak Realm Structure

## Realm

A separate Keycloak realm was created for the project:

- `group7`

This keeps the project users and roles separate from the default Keycloak
`master` realm.

---

## Roles

Two basic roles were configured:

- `admin`
- `user`

The `admin` role is used for users with administrative privileges.  
The `user` role is used for normal users.

---

## Users

The following users were created for testing and validation:

- `nargiza`
- `zhanetta`
- `altynai`
- `faby`
- `mounir`

Each user has login credentials configured in Keycloak.

---

## Role Assignment

The users were assigned roles as follows:

| User | Role |
|---|---|
| `nargiza` | `admin` |
| `zhanetta` | `admin` |
| `altynai` | `user` |
| `faby` | `user` |
| `mounir` | `admin` |

This gives the project a simple role model that can later be used for
authorization rules in other components.

---

## Basic Authentication Flow

The basic authentication flow is:

```text
User -> Keycloak -> authenticated session/token
```

Keycloak checks the user's credentials. If the login is successful, Keycloak
creates an authenticated session and issues the required authentication data.

Other services can then rely on Keycloak instead of handling user passwords
directly.

---

## Authentication and Authorization

Authentication answers the question:

```text
Who is the user?
```

Authorization answers the question:

```text
What is the user allowed to access?
```

In this project, Keycloak provides the base for both parts because it stores
users, roles, and sessions.

---

# Keycloak and Guacamole Integration

## Overview

Keycloak was integrated with Guacamole using OpenID Connect.

This allows users to access Guacamole with their Keycloak account. Guacamole
redirects users to Keycloak for login and then uses the returned token to
complete the login process.

---

## OIDC Authentication Flow

The authentication flow with Guacamole is:

```text
User -> Guacamole -> Keycloak -> Token -> Guacamole -> Desktop
```

The flow works as follows:

1. The user opens Guacamole.
2. Guacamole redirects the user to Keycloak.
3. Keycloak authenticates the user.
4. Keycloak sends a token back to Guacamole.
5. Guacamole validates the token.
6. The user gets access to the assigned desktop connection.

---

## Role of Keycloak

Keycloak is responsible for:

- storing users and roles
- authenticating users
- creating login sessions
- issuing OIDC tokens
- keeping authentication centralized

---

## Role of Guacamole

Guacamole is responsible for:

- redirecting users to Keycloak
- accepting the OIDC login result
- giving the authenticated user access to the desktop connection

Guacamole does not store user passwords locally.

---

## Interaction with Other Components

- Guacamole relies on Keycloak for authentication.
- Backend services trust the authenticated session.
- PostgreSQL stores Keycloak realm data, users, roles, sessions, and clustering
  metadata used by `jdbc-ping`.

---

# Keycloak High Availability

## Overview

Keycloak was changed from a single-instance setup to a high-availability setup.

The goal was to allow more than one Keycloak pod to run at the same time. This
helps the system stay available if one pod fails and also makes it possible to
scale Keycloak under higher load.

---

## Updated Files

The following files were added or updated in `k8s/auth/keycloak/`:

| File | Purpose |
|---|---|
| `deployment.yaml` | Runs Keycloak in production mode with the custom Debian 13 image and `jdbc-ping` clustering |
| `keycloak-hpa.yaml` | Adds autoscaling with minimum 2 and maximum 5 replicas |
| `keycloak-networkpolicy.yaml` | Allows the required cluster communication ports between Keycloak pods |
| `keycloak-ingress.yaml` | Adds sticky session configuration for browser sessions |

---

## Cluster Architecture

Multiple Keycloak pods share session state using Infinispan distributed caching.

Cluster discovery is configured with `jdbc-ping`. This means that Keycloak uses
the shared PostgreSQL database for cluster discovery instead of Kubernetes DNS
discovery.

Important points:

- Keycloak runs with multiple replicas.
- Session data is shared between the replicas.
- Users should not be logged out just because traffic is routed to another pod.
- Cluster communication uses port `7800`.
- Failure detection also needs port `57800`, which is used by FD_SOCK2.

The additional port `57800` was found during debugging by checking open ports
inside the container through `/proc/net/tcp6`. Because of that, the
NetworkPolicy allows both `7800` and `57800` between Keycloak pods.

---

## Scaling

A HorizontalPodAutoscaler was added for Keycloak.

| Setting | Value |
|---|---|
| Minimum replicas | 2 |
| Maximum replicas | 5 |
| Scale trigger | CPU utilization above 80% |

The database connection pool is limited with:

```text
KC_DB_POOL_MAX_SIZE=10
```

This means each Keycloak pod can use up to 10 database connections. With a
maximum of 5 replicas, Keycloak should use about 50 database connections at
most. This helps avoid exhausting PostgreSQL connections when Keycloak scales up.

---

## RBAC

A dedicated ServiceAccount named `keycloak-sa` is used for the Keycloak pods.

The current clustering setup uses `jdbc-ping`, so cluster discovery is handled
through PostgreSQL. This means pod read permissions are not required for
`jdbc-ping`-based discovery.

The ServiceAccount is still kept as part of the deployment structure.

---

## Sticky Sessions

Sticky sessions were enabled in the Ingress.

This means requests from the same browser are usually routed to the same
Keycloak pod. The distributed cache still allows failover between replicas, but
sticky sessions make normal browser sessions more stable.

---

## Verification

The setup can be checked with the following commands.

Check Keycloak pods:

```bash
kubectl get pods -n auth
```

Check the HPA:

```bash
kubectl get hpa -n auth
```

Expected result:

```text
MINPODS: 2
MAXPODS: 5
TARGET CPU: 80%
```

Check the services:

```bash
kubectl get svc -n auth
```

Check Keycloak logs for cluster activity:

```bash
kubectl logs -n auth -l app=keycloak --tail=200 | grep -i cluster
```

Check that the required cluster ports are allowed by the NetworkPolicy:

```bash
kubectl get networkpolicy -n auth
```

For debugging inside a Keycloak pod, the open TCP ports can be checked with:

```bash
kubectl exec -n auth <keycloak-pod-name> -- cat /proc/net/tcp6
```

Port `57800` appears in hex as:

```text
E1C8
```

---

## Summary

Keycloak now runs with multiple replicas, automatic scaling, distributed session
caching, and sticky sessions. The cluster uses `jdbc-ping` through PostgreSQL,
and the NetworkPolicy allows both required cluster ports: `7800` and `57800`.

The database pool limit `KC_DB_POOL_MAX_SIZE=10` was added to avoid using too
many PostgreSQL connections when Keycloak scales up.

---

# User Synchronization Structure

## Overview

A user synchronization component was added to automatically create matching
users in Guacamole and inside the desktop pods.

The synchronization reads users from Keycloak and then provisions them in the
parts of the system where local users are still needed.

Two versions were implemented:

1. CronJob-based synchronization
2. Continuous Deployment-based synchronization with a custom image

The final version uses the continuous Deployment.

---

## CronJob Version

The first version used a Kubernetes CronJob.

The CronJob was defined in:

```text
k8s/auth/keycloak/user-sync.yaml
```

It ran every minute in the `auth` namespace. The container was based on
`alpine:3.19`, and the required tools were installed at container startup.

This worked, but it had two disadvantages:

- tools were installed again on every run
- new users could wait up to one minute before being synchronized

---

## Custom User-Sync Deployment

The CronJob was replaced with a continuously running Deployment.

The custom image contains the required tools already installed. The sync script
runs in a loop and checks for new users every 30 seconds.

Directory structure:

```text
backend/user-sync/
├── Dockerfile       # custom image with pre-installed tools
└── sync.sh          # synchronization script

k8s/auth/
├── user-sync-deployment.yaml   # Deployment in auth namespace
└── user-sync-rbac.yaml         # ServiceAccount, Role, RoleBinding
```

---

## RBAC Structure

The user-sync pod runs in the `auth` namespace but needs access to desktop pods
in the `backend` namespace.

| Resource | Namespace | Purpose |
|---|---|---|
| `ServiceAccount` `user-sync-sa` | `auth` | Identity used by the sync pod |
| `Role` `desktop-pod-exec` | `backend` | Allows listing pods and executing commands in desktop pods |
| `RoleBinding` `user-sync-pod-exec` | `backend` | Connects the ServiceAccount to the Role |

The cross-namespace RoleBinding allows the sync pod to execute commands inside
desktop pods in the `backend` namespace.

---

## Sync Interval

The final sync service runs continuously and checks for users every 30 seconds.

Expected log output:

```text
[sync] Cycle done, sleeping 30s...
```

The script avoids using `--request-timeout` in `kubectl` commands because this
caused problems with in-cluster API server discovery for the used client
version.

---

## Verification

Check that the user-sync pod is running:

```bash
kubectl get pods -n auth -l app=user-sync
```

Check the logs:

```bash
kubectl logs -n auth -l app=user-sync -f
```

Check that the RBAC resources exist:

```bash
kubectl get serviceaccount user-sync-sa -n auth
kubectl get role desktop-pod-exec -n backend
kubectl get rolebinding user-sync-pod-exec -n backend
```

---

## Summary

The user-sync component keeps Keycloak users synchronized with Guacamole and the
desktop pods. The final implementation is a continuously running Deployment with
a custom Docker image and a 30-second sync loop.

This avoids the overhead of the earlier CronJob version and makes user
provisioning faster.
