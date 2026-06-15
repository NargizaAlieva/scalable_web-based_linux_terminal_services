# Testing

## 1. Purpose

This document describes the validation process of the Guacamole layer after deployment.

The objective is to ensure that the system components are running correctly, authentication functions as expected, and browser-based access to desktop sessions is available.

---

## 2. Testing Objectives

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

## 3. Validation Steps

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

Current limitation:

* the XFCE desktop currently displays a black screen after connection
* authentication and networking function correctly
* the remaining issue is related to xrdp/XFCE session startup inside the desktop container

---

## 4. Results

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

Current limitation:

* the XFCE desktop currently opens with a black screen and requires further investigation

---

## 5. Interpretation

The validation confirms successful integration between:

```text
Browser
→ Ingress
→ Keycloak
→ Guacamole
→ PostgreSQL
→ guacd
→ Desktop Backend
```

Authentication, authorization, and desktop connection management function correctly.

The remaining issue is limited to the graphical desktop session startup.

---

## 6. Conclusion

The testing process confirms that the deployment of the Guacamole layer was successful.

Authentication, database integration, ingress routing, and desktop connection management operate correctly.

The system is prepared for scaling, availability testing, and further desktop backend improvements.

---

# Week 4 – Desktop Backend Integration

## Objective

Integrate the Guacamole layer with the desktop backend and validate browser-based remote desktop access.

## Validation

The following checks were performed:

* successful communication between Guacamole and guacd
* successful communication between Guacamole and desktop-service
* RDP connection configuration verified
* desktop connection visible through the browser

## Result

The Guacamole layer was successfully integrated with the desktop backend, establishing end-to-end communication between the access layer and the desktop service.

---

# Week 5 – Authentication and Permission Integration

## Objective

Integrate Guacamole with Keycloak authentication and PostgreSQL-based permission management.

## Validation

The following checks were performed:

* Keycloak deployment running successfully
* OIDC authentication configured correctly
* Guacamole database initialized successfully
* Demo user created in PostgreSQL
* Login through Keycloak successful
* Desktop connection displayed after authentication
* Permissions loaded correctly from the database

## Result

The integration successfully replaced the previous static XML-based authentication approach with Keycloak and PostgreSQL-based authentication.

---

# Week 6 – Guacamole Scaling

## Objective

Validate horizontal scaling and availability of the Guacamole layer.

## Validation

The Guacamole deployment was scaled from 1 to 3 replicas.

The following checks were performed:

* multiple Guacamole pods running simultaneously
* successful browser-based access after scaling
* stable communication with guacd
* Kubernetes Services continued routing requests correctly
* pod recreation after manual pod deletion

Example validation:

```bash
kubectl delete pod <guacamole-pod> -n backend
```

Kubernetes automatically recreated the deleted pod to maintain the configured replica count.

## Result

The scaling setup demonstrates Kubernetes-based horizontal scaling and self-healing behavior.

The deployment remains operational when individual Guacamole pods are removed, confirming basic high-availability capabilities.

---

# Week 7 – Multiple Users and Session Stability

## Objective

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

---

## Validation

### 7.1 Multiple User Login Test

Two separate users were created and tested simultaneously:

* `testuser` — created in Keycloak and assigned desktop connection in PostgreSQL
* `testuser2` — created in Keycloak and assigned desktop connection in PostgreSQL

Both users logged in through Keycloak OIDC and accessed the XFCE desktop
concurrently via separate browser sessions.

Validation commands:

```bash
kubectl exec -it <postgres-pod> -n db -- \
  psql -U postgres_user -d guacamole_db \
  -c "SELECT name FROM guacamole_entity WHERE type='USER';"

kubectl exec -it <postgres-pod> -n db -- \
  psql -U postgres_user -d guacamole_db \
  -c "SELECT * FROM guacamole_connection_history ORDER BY start_date DESC LIMIT 10;"
```

### 7.2 Pod Stability Test

During active user sessions, one Guacamole pod was manually deleted:

```bash
kubectl delete pod <guacamole-pod> -n backend
```

Expected result:

* Kubernetes automatically recreated the deleted pod
* HPA maintained minimum 2 replicas
* remaining pod continued serving active sessions

### 7.3 HPA Status Verification

```bash
kubectl get hpa -n backend
kubectl get pods -n backend
```

Expected result:

* `guacamole-hpa` showing MINPODS: 2, MAXPODS: 5
* all pods in Running state with READY 1/1

## Result

The Week 6 static scaling setup was identified as insufficient for reliable
multi-user operation. Week 7 addressed this by introducing HPA and health probes,
resulting in a self-healing deployment that adapts to load and recovers
automatically from pod failures.

The system successfully handled concurrent user sessions across multiple Guacamole
replicas, confirming stable multi-user behavior and improved high-availability
capabilities compared to the previous static approach.