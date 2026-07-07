# Testing

## Purpose

This document describes the validation process of the Guacamole layer after deployment.

The objective is to ensure that the system components are running correctly, authentication functions as expected, and browser-based access to desktop sessions is available.

---

## Testing Objectives

The testing process focuses on verifying:

* successful creation of Kubernetes resources
* correct execution of containers
* availability of internal services
* accessibility of the Guacamole web interface
* successful authentication through Keycloak
* retrieval of permissions from PostgreSQL
* communication with the desktop backend
* scalability and availability of the Guacamole layer

---

## Contents

* [Week 3 – Initial Guacamole Deployment and Validation](#week-3--initial-guacamole-deployment-and-validation)
* [Week 4 – Desktop Backend Integration](#week-4--desktop-backend-integration)
* [Week 5 – Authentication and Permission Integration](#week-5--authentication-and-permission-integration)
* [Week 6 – Guacamole Scaling](#week-6--guacamole-scaling)
* [Week 7 – Multiple Users and Session Stability](#week-7--multiple-users-and-session-stability)
* [Week 8 – Security, Session Stability and User Lifecycle](#week-8--security-session-stability-and-user-lifecycle)
* [Issue 1 – Multi-User Access Validation](#issue-1--multi-user-access-validation)
* [Issue 2 – Guacamole Scaling Validation](#issue-2--guacamole-scaling-validation)

---

## Week 3 – Initial Guacamole Deployment and Validation

### 3.1 Pod Status

The first step is to verify that all pods are running:

```bash
kubectl get pods -A
```

Expected result:

* guacd pod in Running state
* guacamole pod in Running state
* keycloak pod in Running state
* desktop pod in Running state
* PostgreSQL pod in Running state

---

### 3.2 Service Availability

Next, the services are checked:

```bash
kubectl get svc -A
```

Expected result:

* service for guacd available
* service for guacamole available
* service for keycloak available
* service for desktop backend available
* service for PostgreSQL available

---

### 3.3 Browser Access

The Guacamole web interface is accessed through Kubernetes Ingress.

The following URL is used:

```text
http://hello.local/guacamole/
```

Expected result:

* the browser redirects the user to Keycloak authentication
* the login page is displayed correctly
* successful authentication redirects the user back to Guacamole

For troubleshooting purposes, local port-forwarding can also be used:

```bash
kubectl port-forward svc/guacamole-service 8081:8080 -n backend
```

---

### 3.4 Authentication Test

Authentication is performed through Keycloak using OpenID Connect (OIDC).

Test credentials:

```text
username: testuser
password: test123
```

Expected result:

* successful Keycloak login
* redirection back to Guacamole
* desktop connection becomes visible

---

### 3.5 Database Integration Test

The Guacamole deployment uses PostgreSQL for storing users, connections, and permissions.

The following validations were performed:

* Guacamole database created successfully
* Guacamole schema imported successfully
* Demo data imported successfully
* User permissions loaded from the database
* Desktop connection visible after login

Expected result:

* user authentication succeeds
* permissions are retrieved from PostgreSQL
* assigned connections are displayed correctly

---

### 3.6 Desktop Connection Test

After authentication, the user selects the available desktop connection.

The connection uses:

```text
desktop-service:3389
```

Expected result:

* connection is visible in the interface
* RDP session starts successfully
* communication between Guacamole and the desktop backend is established

Status at time of this test (Week 3):

* the XFCE desktop displayed a black screen after connection
* authentication and networking functioned correctly
* the remaining issue was related to xrdp/XFCE session startup inside the desktop container

This was resolved in Week 4 (Desktop Backend Integration) — see below. From
Week 4 onward, the desktop session renders correctly and Week 7 confirms
successful concurrent XFCE sessions for multiple users.

---

### Results

The validation confirms that:

* all pods are running without errors
* services are correctly configured
* communication between Guacamole and guacd is functional
* Keycloak authentication works correctly
* OIDC integration is operational
* PostgreSQL authentication and permissions work correctly
* ingress routing is functional
* desktop connections are displayed successfully
* communication with the desktop backend is established

At the time of this Week 3 pass, the XFCE desktop still opened with a black
screen; this was investigated and resolved in Week 4 (see below).

---

### Interpretation

The validation confirms successful integration across all layers of the access flow.
The full step-by-step access flow is documented in [Issue 1 – Multi-User Access Validation](#issue-1--multi-user-access-validation).

Authentication, authorization, and desktop connection management function correctly.

The remaining issue is limited to the graphical desktop session startup.

---

### Conclusion

The testing process confirms that the deployment of the Guacamole layer was successful.

Authentication, database integration, ingress routing, and desktop connection management operate correctly.

The system is prepared for scaling, availability testing, and further desktop backend improvements.

---

## Week 4 – Desktop Backend Integration

### Objective

Integrate the Guacamole layer with the desktop backend and validate browser-based remote desktop access.

### Validation

The following checks were performed:

* successful communication between Guacamole and guacd
* successful communication between Guacamole and desktop-service
* RDP connection configuration verified
* desktop connection visible through the browser

### Result

The Guacamole layer was successfully integrated with the desktop backend, establishing end-to-end communication between the access layer and the desktop service.

---

## Week 5 – Authentication and Permission Integration

### Objective

Integrate Guacamole with Keycloak authentication and PostgreSQL-based permission management.

### Validation

The following checks were performed:

* Keycloak deployment running successfully
* OIDC authentication configured correctly
* Guacamole database initialized successfully
* Demo user created in PostgreSQL
* Login through Keycloak successful
* Desktop connection displayed after authentication
* Permissions loaded correctly from the database

### Result

The integration successfully replaced the previous static XML-based authentication approach with Keycloak and PostgreSQL-based authentication.

---

## Week 6 – Guacamole Scaling

### Objective

Validate horizontal scaling and availability of the Guacamole layer.

### Validation

The Guacamole deployment was scaled from 1 to 3 replicas.

The following checks were performed:

* multiple Guacamole pods running simultaneously
* successful browser-based access after scaling
* stable communication with guacd
* Kubernetes Services continued routing requests correctly
* pod recreation after manual pod deletion

Detailed scaling commands and HPA validation are documented in [Issue 2 – Guacamole Scaling Validation](#issue-2--guacamole-scaling-validation).

### Result

The scaling setup demonstrates Kubernetes-based horizontal scaling and self-healing behavior.

The deployment remains operational when individual Guacamole pods are removed, confirming basic high-availability capabilities.

---

## Week 7 – Multiple Users and Session Stability

### Objective

Validate that multiple users can access the system simultaneously and that sessions
remain stable under concurrent usage.

During Week 6, the Guacamole deployment was scaled manually to 3 static replicas.
However, this approach was insufficient — static replicas do not adapt to actual load
and do not guarantee availability when pods fail unexpectedly.

In Week 7, the scaling was improved by replacing the static replica count with a
HorizontalPodAutoscaler (HPA). This allows Kubernetes to automatically adjust the
number of Guacamole instances based on CPU utilization, with a minimum of 2 replicas
and a maximum of 5.

Additionally, health probes (readinessProbe and livenessProbe) were added to the
Guacamole deployment to ensure that traffic is only routed to fully started pods
and that unresponsive pods are automatically restarted.

### Validation

#### 7.1 Multiple User Login Test

Two separate users were created and tested simultaneously:

* `testuser` — created in Keycloak and assigned desktop connection in PostgreSQL
* `testuser2` — created in Keycloak and assigned desktop connection in PostgreSQL

Both users logged in through Keycloak OIDC and accessed the XFCE desktop
concurrently via separate browser sessions. Detailed SQL validation commands
are documented in [Issue 1 – Multi-User Access Validation](#issue-1--multi-user-access-validation).

#### 7.2 Pod Stability Test

During active user sessions, one Guacamole pod was manually deleted. Kubernetes
automatically recreated the deleted pod, HPA maintained the minimum 2 replicas,
and the remaining pod continued serving active sessions without interruption.
Detailed commands are documented in [Issue 2 – Guacamole Scaling Validation](#issue-2--guacamole-scaling-validation).

#### 7.3 HPA Status Verification

Both `guacamole-hpa` and `guacd-hpa` were verified to be active with MINPODS: 2
and MAXPODS: 5. All pods were in Running state with READY 1/1. Detailed HPA
inspection commands are documented in [Issue 2 – Guacamole Scaling Validation](#issue-2--guacamole-scaling-validation).

### Result

The Week 6 static scaling setup was identified as insufficient for reliable
multi-user operation. Week 7 addressed this by introducing HPA and health probes,
resulting in a self-healing deployment that adapts to load and recovers
automatically from pod failures.

The system successfully handled concurrent user sessions across multiple Guacamole
replicas, confirming stable multi-user behavior and improved high-availability
capabilities compared to the previous static approach.

---

## Week 8 – Security, Session Stability and User Lifecycle

### Objective

Harden the Guacamole layer with network-level traffic restrictions, enforce HA from initial deployment, and complete the user lifecycle with automatic removal of deleted users.

### 8.1 NetworkPolicy Validation

NetworkPolicies were applied to restrict traffic between Guacamole layer components.

#### Verify policies exist

```bash
kubectl get networkpolicy -n backend
```

Expected result: `guacamole-netpol` and `guacd-netpol` are listed.

#### Verify guacamole egress to guacd

```bash
GUAC_POD=$(kubectl get pod -n backend -l app=guacamole \
  -o jsonpath='{.items[0].metadata.name}')

kubectl exec -n backend "$GUAC_POD" -- \
  sh -c "nc -z guacd 4822 2>/dev/null && echo open"
```

Expected result: `open`

#### Verify guacd egress to desktop

```bash
GUACD_POD=$(kubectl get pod -n backend -l app=guacd \
  -o jsonpath='{.items[0].metadata.name}')

kubectl exec -n backend "$GUACD_POD" -- \
  sh -c "nc -z desktop-service 3389 2>/dev/null && echo open"
```

Expected result: `open`

#### Verify blocked traffic (guacd should not reach PostgreSQL)

```bash
kubectl exec -n backend "$GUACD_POD" -- \
  sh -c "nc -z -w2 postgres-cluster-rw.db.svc.cluster.local 5432 2>/dev/null && echo open || echo blocked"
```

Expected result: `blocked`

---

### 8.2 Baseline Replicas Validation

Both deployments now define `replicas: 2` explicitly, ensuring HA is enforced from initial deployment before HPA takes over.

```bash
kubectl get deployment guacamole-deployment -n backend \
  -o jsonpath='{.spec.replicas}'

kubectl get deployment guacd-deployment -n backend \
  -o jsonpath='{.spec.replicas}'
```

Expected result: `2` for both.

---

### 8.3 Session Affinity Validation

Session affinity is handled at the ingress level through cookie-based routing. Verify the annotation is present on the ingress:

```bash
kubectl get ingress guacamole-ingress -n backend \
  -o jsonpath='{.metadata.annotations}'
```

Expected result: `nginx.ingress.kubernetes.io/affinity: cookie` and `nginx.ingress.kubernetes.io/session-cookie-name: GUACAMOLE_ROUTE` are present.

---

### 8.4 User Removal Validation

Deleting or disabling a user in Keycloak immediately prevents future OIDC
authentication. The user-sync service removes the stale Linux account from
desktop pods during its next cycle but preserves the shared home directory.

#### Verify access is revoked and the Linux account is removed

```bash
kubectl logs -n auth deployment/user-sync --tail=100
kubectl exec -n backend <desktop-pod> -- getent passwd <deleted-user>
```

Delete the user in Keycloak admin console, verify that a new Guacamole login is
rejected, wait 30 seconds for the next sync cycle, then check the desktop pod.

Expected result: OIDC login is rejected and `getent` returns no Linux account.
The user's shared home directory is retained for controlled cleanup or recovery.

#### Verify Linux user is removed from desktop pods

```bash
DESKTOP_POD=$(kubectl get pod -n backend -l app=desktop \
  -o jsonpath='{.items[0].metadata.name}')

kubectl exec -n backend "$DESKTOP_POD" -- id <deleted-username>
```

Expected result: `id: '<deleted-username>': no such user`

---

### Result

Week 8 validation confirms that:

* NetworkPolicies correctly restrict traffic between Guacamole, guacd, PostgreSQL, Keycloak, and desktop
* baseline replicas of 2 are enforced from initial deployment on both components
* session affinity is active with a 48-hour cookie timeout (`session-cookie-max-age`/`session-cookie-expires: 172800`), preventing mid-session routing changes
* deleted Keycloak users immediately lose OIDC access, while stale Linux
  accounts are removed from desktop pods within one sync cycle

---

## Issue 1 – Multi-User Access Validation

Detailed step-by-step validation referenced from the weekly sections above.

### Objective

Ensure that multiple users can authenticate through Keycloak and access the XFCE
desktop through Guacamole independently and reliably.

### Access Flow

The full access flow for each user is:

```text
Browser
→ NGINX Ingress (hello.local/guacamole/)
→ Guacamole web application
→ Keycloak OIDC (redirect to keycloak.local)
→ Keycloak login page
→ Token returned to Guacamole
→ Guacamole reads permissions from PostgreSQL
→ User sees assigned connections
→ Guacamole sends RDP request to guacd
→ guacd establishes RDP session to desktop-service:3389
→ XFCE desktop session
```

Authorization is derived directly from the OIDC token. Every Keycloak user
inherits the `all-users` realm role, the Guacamole client emits that role in the
`groups` claim, and the PostgreSQL extension associates it with the database
group of the same name. The database group holds READ permission on the
"XFCE Desktop" connection. No per-user Guacamole database provisioning is
required.

### Validation

#### 1.1 Verify the Keycloak OIDC Role and Mapper

```bash
grep -n '"name": "all-users"' \
  k8s/auth/keycloak/realm-export/group7-realm.json
grep -n '"claim.name": "groups"' \
  k8s/auth/keycloak/realm-export/group7-realm.json
```

Expected result: the default `all-users` role and Guacamole groups mapper exist.

#### 1.2 Verify all-users Group Permissions

```bash
PGPOD=$(kubectl get pod -n db -l cnpg.io/instanceRole=primary \
  -o jsonpath='{.items[0].metadata.name}')

kubectl exec -n db "$PGPOD" -- \
  psql -U postgres_user -d guacamole_db \
  -c "SELECT ge.name AS group_name, gc.connection_name, gcp.permission
      FROM guacamole_connection_permission gcp
      JOIN guacamole_entity ge ON gcp.entity_id = ge.entity_id
      JOIN guacamole_connection gc ON gcp.connection_id = gc.connection_id
      WHERE ge.type = 'USER_GROUP';"
```

Expected result: `all-users` group has READ on `XFCE Desktop`.

#### 1.3 Verify Guacamole Reads the Groups Claim

```bash
kubectl get deployment guacamole-deployment -n backend \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="OPENID_GROUPS_CLAIM_TYPE")].value}'
```

Expected result: `groups`.

#### 1.4 Verify Connection History (after login)

```bash
kubectl exec -n db "$PGPOD" -- \
  psql -U postgres_user -d guacamole_db \
  -c "SELECT username, connection_name, start_date
      FROM guacamole_connection_history
      ORDER BY start_date DESC LIMIT 10;"
```

Expected result: entries for both `testuser` and `testuser2` with recent timestamps.

#### 1.5 Multi-User Browser Test

Open two separate browser sessions (or two different browsers) and log in as
`testuser` and `testuser2` simultaneously at `http://hello.local/guacamole/`.

Expected result:
* both users are redirected to Keycloak and authenticate successfully
* both users see the "XFCE Desktop" connection
* both users can open a desktop session concurrently
* sessions are independent — one user's session does not affect the other

### Result

The multi-user access validation confirms that:

* authorization is derived directly from the Keycloak OIDC groups claim
* all authenticated realm users receive desktop access through `all-users`
* user-sync is limited to Linux account lifecycle management
* concurrent sessions across multiple Guacamole replicas are stable
* connection permissions are enforced correctly through PostgreSQL

---

## Issue 2 – Guacamole Scaling Validation

Detailed step-by-step validation referenced from the weekly sections above.

### Objective

Demonstrate that the Guacamole layer scales horizontally using HorizontalPodAutoscalers
and remains available during scaling events.

### HPA Configuration

Two HPAs are configured in the `backend` namespace:

| Component   | Min Replicas | Max Replicas | CPU Target |
|-------------|-------------|-------------|------------|
| guacamole   | 2           | 5           | 70%        |
| guacd       | 2           | 5           | 70%        |

Both components scale in proportion, ensuring that the protocol proxy layer (guacd)
does not become a bottleneck as Guacamole scales out.

### Validation

#### 2.1 Verify HPA Configuration

```bash
kubectl get hpa -n backend
```

Expected result:

```
NAME            REFERENCE                        TARGETS   MINPODS   MAXPODS   REPLICAS
guacamole-hpa   Deployment/guacamole-deployment  <x>%/70%  2         5         2
guacd-hpa       Deployment/guacd-deployment      <x>%/70%  2         5         2
```

Inspect full HPA details:

```bash
kubectl describe hpa guacamole-hpa -n backend
kubectl describe hpa guacd-hpa -n backend
```

#### 2.2 Manual Scale-Up Test

Scale Guacamole to 4 replicas manually and verify:

```bash
kubectl scale deployment guacamole-deployment --replicas=4 -n backend
kubectl get pods -n backend -l app=guacamole -w
```

Expected result: 4 Guacamole pods reach Running state.

Verify Guacamole is still reachable after scaling:

```bash
curl -s -o /dev/null -w "%{http_code}" http://hello.local/guacamole/
```

Expected result: HTTP 200 or 302 (redirect to Keycloak).

#### 2.3 Pod Failure Recovery Test

Delete one Guacamole pod during active access:

```bash
GUAC_POD=$(kubectl get pod -n backend -l app=guacamole \
  -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$GUAC_POD" -n backend
```

Monitor recovery:

```bash
kubectl get pods -n backend -l app=guacamole -w
```

Expected result:
* Kubernetes recreates the deleted pod automatically
* HPA maintains at least 2 running replicas
* the remaining replica continues serving requests without interruption

#### 2.4 guacd Scaling Test

```bash
kubectl scale deployment guacd-deployment --replicas=3 -n backend
kubectl get pods -n backend -l app=guacd -w
```

Expected result: 3 guacd pods in Running state.

Verify guacd service has endpoints for all replicas:

```bash
kubectl get endpoints guacd -n backend
```

Expected result: 3 endpoint IP addresses listed.

#### 2.5 Session Continuity Note

Guacamole maintains active desktop sessions through persistent WebSocket connections
to guacd. Once a session is established, it is tied to a specific guacd instance for
its lifetime. Scaling guacd up does not interrupt active sessions — new connections
are distributed across available guacd replicas by the Kubernetes Service.

### Result

The scaling validation confirms that:

* HPA is configured and active for both Guacamole and guacd
* both components scale independently between 2 and 5 replicas
* Kubernetes recreates failed pods automatically within seconds
* active sessions are not interrupted by pod failures in the Guacamole layer
* the Guacamole layer is prepared for increased load through automatic CPU-based scaling
