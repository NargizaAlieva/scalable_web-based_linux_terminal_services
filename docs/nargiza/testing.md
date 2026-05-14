# Testing

## Overview

This document describes the validation of the PostgreSQL deployment and its internal connectivity within the Kubernetes cluster.

The testing focuses on verifying that the database is correctly deployed, accessible within the cluster, and ready for integration with other system components.

---

# PostgreSQL Testing and Verification (Week 2)

## Pod Verification

Command:
```bash
kubectl get pods -n db
```

Result:

* PostgreSQL pod is in Running state
* no restarts observed

---

## Service Verification

Command:
```bash
kubectl get svc -n db
```

Result:

* `postgres-service` created successfully
* type: ClusterIP
* port 5432 exposed for internal access

---

## Internal Connectivity Test

A temporary PostgreSQL client pod was created:

```bash
kubectl run postgres-client --rm -it --image=postgres:16 -n db -- bash
```

Inside the container, a connection test was performed:

```bash
psql -h postgres-service -U postgres_user -d postgres_db
```

Result:

* connection established successfully
* PostgreSQL prompt displayed
* database accessible from within the cluster

---

## Verification Results

The testing confirms that:

* Kubernetes Service routing is functioning correctly
* DNS resolution (postgres-service) is working
* PostgreSQL accepts internal connections
* authentication via configured credentials is successful

---

## Summary (Week 2)

The PostgreSQL deployment is fully operational and accessible within the Kubernetes cluster.

All required connectivity and functionality checks have been successfully validated. The database is ready for integration with authentication and backend components in the next development stages.

---

# Database Validation (Week 3)

This section describes the validation of database operations and data integrity.

The goal is to verify that the schema supports correct data manipulation and enforces constraints.

---

## Execution of Validation Scripts

The validation was performed using SQL scripts executed inside the PostgreSQL container:

### Linux/macOS

```bash
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < k8s/db/postgres/validation.sql
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < k8s/db/postgres/integrity-test.sql
```

### PowerShell (Windows)

```bash
Get-Content .\k8s\db\postgres\validation.sql | kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db
Get-Content .\k8s\db\postgres\integrity-test.sql | kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db
```

Replace `<postgres-pod>` with the actual pod name obtained from:

`kubectl get pods -n db`

---

## CRUD Operations

The following operations were tested using SQL scripts:

### Insert

- inserted user into `app_users`
- inserted connection configuration into `connection_config`

Result:

* records successfully created

---

### Read

- queried both tables using `SELECT`

Result:

* stored data returned correctly

---

### Update

- updated user role

Result:

* data updated successfully

---

### Delete

- deleted user from `app_users`

Result:

* corresponding `connection_config` entries removed automatically (CASCADE)

---

## Constraint Validation

The following constraints were tested:

### UNIQUE Constraint

- duplicate username insertion attempted
- duplicate email insertion attempted

Result:

* database rejected duplicate entries

---

### CHECK Constraints

- invalid port value tested
- empty values tested

Result:

* invalid data rejected

---

### ENUM Constraint

- invalid protocol value tested

Result:

* only allowed values (`RDP`, `SSH`, `VNC`) accepted

---

## Validation Results

The database correctly enforces:

* data consistency
* relationship integrity
* constraint validation

All CRUD operations function as expected, and invalid data is prevented from being stored.

---

## Summary (Week 3)

In Week 3, database operations and constraints were successfully validated.

The results confirm that the schema is functional, reliable, and ready for integration with other system components.

---

# Authentication Testing (Week 4)

## Overview

This section describes the validation of the Keycloak authentication system.

The goal is to verify that user authentication works correctly and that multiple users can access the system.

---

## Test Environment

Keycloak is accessed locally via port-forwarding:

http://localhost:8080

User login testing is performed through the realm interface:

http://localhost:8080/realms/group7/account

---

## Successful Login

Test:

- login with valid credentials (e.g., `nargiza`)

Result:

- user is successfully authenticated
- access to account page is granted

---

## Failed Login

Test:

- login with incorrect password

Result:

- authentication is rejected
- access is denied

---

## Multiple Users

Test:

- login with different users (`zhanetta`, `altynai`)

Result:

- each user can log in independently
- sessions are handled correctly

---

## Role Verification

Test:

- verify assigned roles for each user in Keycloak

Result:

- roles (`admin`, `user`) are correctly assigned
- users are mapped to expected roles

---

## Validation Results

The authentication system behaves as expected:

- valid users can log in
- invalid credentials are rejected
- multiple users are supported
- role configuration is correctly applied

---

## Summary (Week 4)

Keycloak authentication was successfully validated.

The system correctly handles user authentication, rejects invalid login attempts, and supports multiple users with assigned roles. This confirms that the authentication layer is functional and ready for integration.

---

---

# Authentication Integration Testing (Week 5)

## Overview

This section validates the integration between Keycloak and Guacamole using OpenID Connect (OIDC).

The goal is to ensure that authentication is fully delegated to Keycloak and that only authenticated users can access the system.

---

## Test Environment

Guacamole and Keycloak were accessed locally using port-forwarding:

- Guacamole: http://localhost:8081/guacamole/
- Keycloak: http://localhost:8080

---

## Authentication Flow Test

Test:

- Access Guacamole in browser

Result:

- user is automatically redirected to Keycloak login page

---

## Successful Login

Test:

- login with valid user (e.g., `nargiza`)

Result:

- authentication successful
- user redirected back to Guacamole
- access granted without local login

---

## Multiple Users

Test:

- login with different users (`altynai`, `zhanetta`)

Result:

- each user can log in independently
- sessions are handled separately
- no conflicts between user sessions

---

## Failed Login

Test:

- login with incorrect credentials

Result:

- authentication is rejected by Keycloak
- access to Guacamole is denied

---

## Access Control Verification

Test:

- attempt to access Guacamole without authentication

Result:

- access is not possible
- user is redirected to Keycloak login

---

## Redeployment Validation

A clean redeployment test was performed to verify that the Keycloak authentication setup can be restored automatically from the GitLab manifests.

The following steps were tested:

- delete and recreate the Keycloak deployment
- recreate the realm ConfigMap
- restart Keycloak
- validate automatic realm restoration

---

## Redeployment Results

Keycloak successfully started after redeployment and automatically restored:

- the `group7` realm
- the `guacamole` OpenID client configuration

Keycloak logs confirmed successful realm import during startup.

The validation confirms that the authentication setup is reproducible and can be restored without manual recreation of realms or clients.

---

## Summary (Week 5)

In Week 5, the integration between Keycloak and Guacamole was successfully validated.

The system now enforces centralized authentication and ensures secure access control across all users.

This confirms that the authentication layer is fully functional within the distributed system.

---

# PostgreSQL Persistence Testing (Week 6)

## Overview

This section validates persistent storage for PostgreSQL using a Kubernetes Persistent Volume Claim (PVC).

The goal is to verify that authentication and configuration data survive PostgreSQL pod recreation and restart.

---

## PVC Verification

Command:

```bash
kubectl get pvc -n db
```

Result:
- postgres-pvc successfully created
- PVC status is Bound

---

## PostgreSQL Pod Verification

Command:

```bash
kubectl get pods -n db
```

Result:
- PostgreSQL pod is in Running state
- pod starts successfully with attached persistent storage

---

## Keycloak Data Verification

The PostgreSQL database was checked to confirm that Keycloak data exists.

Command:

```bash
kubectl exec -it -n db deployment/postgres-deployment -- psql -U postgres_user -d postgres_db
```

Validation queries:

```bash
SELECT name FROM realm;
SELECT username FROM user_entity;
```

Result:
- group7 realm exists
- Keycloak users are stored in the database

---

## Persistence Validation

The PostgreSQL pod was restarted:

```bash
kubectl delete pod -n db -l app=postgres
```

After the pod restarted, the same validation queries were executed again.

Result:
- Keycloak realm data remained available
- users remained stored in the database
- authentication data survived pod recreation

---

## Validation Results

The validation confirms that:
- PostgreSQL data is stored on persistent storage
- database files are not lost after pod restart
- PVC integration functions correctly
- Keycloak authentication data is durable

---

## Summary (Week 6)

In Week 6, PostgreSQL persistence was successfully validated using a Kubernetes Persistent Volume Claim.

The database now preserves authentication and configuration data independently from the PostgreSQL container lifecycle, ensuring reliable recovery after restart or redeployment.