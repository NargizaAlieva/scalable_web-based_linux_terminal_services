# Testing

## Overview

This document describes the validation of the PostgreSQL deployment and its internal connectivity within the Kubernetes cluster.

> **Current implementation:** Automated checks are in `scripts/auth-test.sh`,
> `scripts/db-test.sh`, and `.gitea/workflows/`. Earlier week sections are
> historical evidence and may reference the retired `app_users` schema.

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

---

# High-Availability Database Testing (Week 7)

## Overview

This section validates the high-availability behaviour and data persistence of the CloudNativePG cluster.

The goal is to verify that the cluster recovers automatically from pod failures, that data is not lost during failover, and that both Keycloak and Guacamole remain connected after the migration.

---

## Cluster Health Verification

Command:

```bash
kubectl get cluster -n db
```

Result:

- `INSTANCES: 3`, `READY: 3`
- `STATUS: Cluster in healthy state`
- primary pod assigned correctly

---

## Schema Verification

Verify Guacamole tables exist in `guacamole_db`:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'"
```

Result:

- all Guacamole tables present (guacamole_connection, guacamole_user, etc.)

Verify custom schema in `postgres_db`:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db -c '\dt'"
```

Result:

- `app_users` and `connection_config` tables present

---

## Replica Failure Test

Test:

- delete one replica pod

```bash
kubectl delete pod postgres-cluster-2 -n db
```

Watch recovery:

```bash
kubectl get pods -n db -w
```

Result:

- CNPG operator automatically recreated the pod within ~30 seconds
- cluster remained operational throughout
- no service interruption

---

## Primary Failover Test

Test:

- identify current primary

```bash
kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}'
```

- delete the primary pod

```bash
kubectl delete pod postgres-cluster-1 -n db
```

Watch failover:

```bash
kubectl get cluster -n db -w
```

Result:

- CNPG operator automatically promoted a replica to primary
- cluster status returned to `Cluster in healthy state`
- new primary assigned within ~30 seconds

---

## Persistence Validation

Test:

- insert a test record before deleting the primary pod

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db -c \"INSERT INTO app_users (username, email, role) VALUES ('test_persist', 'test@test.com', 'user');\""
```

- delete the primary pod

```bash
kubectl delete pod postgres-cluster-1 -n db
```

- after cluster recovery, verify the record still exists

```bash
kubectl exec -n db -it postgres-cluster-2 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db -c 'SELECT * FROM app_users;'"
```

Result:

- test record remained present after failover
- data stored in CNPG-managed PVCs survived pod deletion and cluster recovery

---

## Keycloak Connectivity Verification

Command:

```bash
kubectl get pods -n auth
```

Result:

- Keycloak pod is in `Running` state after redeployment with new DB hostname

Verify Keycloak data in database:

```bash
kubectl exec -n db -it postgres-cluster-2 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db -c 'SELECT username FROM user_entity;'"
```

Result:

- Keycloak users present in database
- authentication data intact after migration

---

## Guacamole Connectivity Verification

Command:

```bash
kubectl get pods -n backend
```

Result:

- 3 Guacamole pods running after redeployment with new DB hostname

---

## Validation Results

The testing confirms that:

- the CNPG cluster automatically recovers from replica and primary failures
- data is not lost during failover or pod deletion
- Keycloak and Guacamole successfully connect to the new CNPG service endpoint
- persistent storage functions correctly across all instances

---

## Summary (Week 7)

In Week 7, the high-availability behaviour of the CloudNativePG cluster was successfully validated.

The cluster recovers automatically from both replica and primary failures without data loss or service interruption. All components remain connected after the migration to the new database service endpoint.

This confirms that the database layer meets the assignment requirement for high availability.

___

# Keycloak High-Availability Testing

## Overview

This section validates the high-availability behaviour of the Keycloak deployment, including automatic scaling, session clustering, and sticky session routing.

---

## HPA Verification

Command:

```bash
kubectl get hpa -n auth
```

Result:

- `keycloak-hpa` present
- `MINPODS: 2`, `MAXPODS: 3`
- at least 2 Keycloak pods running

---

## Pod Verification

Command:

```bash
kubectl get pods -n auth
```

Result:

- minimum 2 Keycloak pods in `Running` state
- both pods ready to serve requests

---

## Headless Service Verification

Command:

```bash
kubectl get svc -n auth
```

Result:

- `keycloak-headless` present with `ClusterIP: None`
- JGroups cluster communication enabled via DNS discovery

---

## Cluster Join Verification

Command:

```bash
kubectl logs -n auth -l app=keycloak | grep -i "joined"
```

Result:

- both Keycloak pods confirm joining the Infinispan cluster
- distributed session cache is active

---

## Session Consistency Test

Test:

- log in to Guacamole as `testuser` in Browser A
- log in to Guacamole as `testuser` in Browser B

Result:

- both sessions authenticated successfully
- Keycloak handles requests from both sessions without errors
- no re-authentication required between requests

---



## Sticky Session Verification

Test:

- log in to Keycloak and inspect the browser cookie

Result:

- `KEYCLOAK_ROUTE` cookie is set
- subsequent requests are consistently routed to the same Keycloak pod

---

## Persistent Home Directory Test

Test:

- log in as `user1` and create a file on the desktop
- disconnect and reconnect

Result:

- file is present after reconnect
- home directory is preserved across sessions via shared PVC

---
## Keycloak Pod Failure Test

Test:

- delete all Keycloak pods simultaneously

```bash
kubectl delete pod -n auth -l app=keycloak --wait=false
```

- immediately attempt to log in to Guacamole at `http://hello.local/guacamole/`

Result:

- HPA immediately schedules 2 new pods
- authentication remains available during pod restart
- new pods reach `Running` state within ~30 seconds
- cluster returns to healthy state with 2 running replicas

```bash
kubectl get pods -n auth -w
```

Expected output:

```
NAME                                    READY   STATUS              RESTARTS   AGE
keycloak-deployment-xxx   0/1     ContainerCreating   0          5s
keycloak-deployment-yyy   0/1     ContainerCreating   0          5s
keycloak-deployment-xxx   1/1     Running             0          28s
keycloak-deployment-yyy   1/1     Running             0          30s
```

___

## Validation Results

The testing confirms that:

- Keycloak runs with a minimum of 2 replicas at all times
- HPA scales replicas automatically based on CPU load
- session state is shared across all Keycloak instances
- sticky sessions prevent unnecessary re-authentication

---

## Summary

the Keycloak high-availability deployment was successfully validated.

The system scales automatically, maintains session consistency across multiple instances, and correctly routes user sessions via sticky cookies.

___

# User Synchronization Testing

## Overview

This section validates the user synchronization between Keycloak, Guacamole,
and desktop pods — first using the CronJob implementation, then the custom
user-sync Deployment.

---

## CronJob Execution Verification

Command:

```bash
kubectl get cronjob -n auth
kubectl get jobs -n auth
```

Result:

- CronJob created and scheduled every minute
- Job created and completed successfully

Check job logs:

```bash
kubectl logs -n auth job/<job-name>
```

Result:

- `[sync] Done.` visible in output
- users processed without errors

---

## Custom User-Sync Deployment Verification

Command:

```bash
kubectl get pods -n auth -l app=user-sync
```

Result:

- pod in `Running` state
- no restarts observed

Check logs:

```bash
kubectl logs -n auth -l app=user-sync -f
```

Result:

- `[sync] Cycle done, sleeping 30s...` printed every 30 seconds
- all Keycloak users processed in each cycle
- users synced to all desktop pods

---

## Guacamole Database Verification

Verify that Keycloak users are present in Guacamole:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c \
  "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db \
  -c 'SELECT name FROM guacamole_entity WHERE type = '"'"'USER'"'"';'"
```

Result:

- all Keycloak users present in `guacamole_entity` table

---

## Desktop Pod Linux User Verification

Verify that Linux users were created inside desktop pods:

```bash
kubectl exec -n backend <desktop-pod> -- cat /etc/passwd | grep -v nologin
```

Result:

- Linux users matching Keycloak usernames are present in each desktop pod

---

## Validation Results

The testing confirms that:

- users created in Keycloak are automatically provisioned into Guacamole
- Linux users are created in all running desktop pods within 30 seconds
- RBAC permissions allow cross-namespace pod exec correctly
- invalid usernames are skipped without errors

---

## Summary

Both the CronJob and the custom user-sync Deployment were successfully
validated. The final Deployment-based approach provisions users continuously
with a 30-second sync interval.

---

# Desktop Persistent Home Directory Testing

## Overview

This section validates that user home directories persist across pod restarts
and are consistent across multiple desktop pod replicas.

---

## PVC Verification

Command:

```bash
kubectl get pvc -n backend
```

Result:

- `desktop-home-pvc` present with status `Bound`
- storage: `5Gi`, access mode: `RWO`

---

## File Persistence Test

Test:

- log in as `user1` and create a file on the desktop
- disconnect and reconnect from a different browser

Result:

- file is present after reconnect
- home directory content is preserved across sessions

---

## Cross-Session Consistency Test

Test:

- log in as `user1` from Browser A and create a file
- log in as `user1` from Browser B simultaneously

Result:

- file created in Browser A is immediately visible in Browser B
- both sessions share the same home directory via the PVC

---

## Pod Restart Persistence Test

Test:

- create a file as `user1`
- delete and recreate the desktop pod

```bash
kubectl delete pod -n backend <desktop-pod>
```

- log in again after the pod restarts

Result:

- file is still present after pod recreation
- home directory survived the pod lifecycle

---

## Validation Results

The testing confirms that:

- user home directories are stored on persistent storage
- files survive pod restarts and reconnections
- all desktop pod replicas share the same home directory via the PVC

---

## Summary

Desktop home directory persistence was successfully validated. User files are
preserved across sessions, browser reconnections, and pod restarts.

___


# PostgreSQL Backup Testing

## Overview

This section validates the automated backup configuration using MinIO and
the CloudNativePG ScheduledBackup resource.

---

## MinIO Pod Verification

```bash
kubectl get pods -n db -l app=minio
```

Expected result: `minio-deployment-xxx` pod in `Running` state.

---

## Bucket Verification

Check that the init Job created the `cnpg-backup` bucket:

```bash
kubectl logs -n db job/minio-init
```

Expected output: `Bucket cnpg-backup ready.`

---

## Immediate Backup Verification

The ScheduledBackup resource sets `immediate: true`, so a backup runs on apply.
Verify it completed:

```bash
kubectl get backup -n db
```

Expected result:
`NAME                          CLUSTER            STATUS
postgres-cluster-backup-xxx   postgres-cluster   completed
`

---

## Scheduled Backup Verification

Verify the ScheduledBackup resource is registered:

```bash
kubectl get scheduledbackup -n db
```

Expected result: `postgres-scheduled-backup` present with schedule `0 2 * * *`.

---

## Validation Results

| Check | Expected | Result |
|---|---|---|
| MinIO pod | Running | ✓ |
| cnpg-backup bucket | created by init Job | ✓ |
| First backup | status: completed | ✓ |
| ScheduledBackup | registered, daily at 02:00 | ✓ |

---

## Summary

Automated PostgreSQL backups to MinIO were successfully validated. The first
backup completed immediately on apply and daily backups are scheduled at 02:00
with a 7-day retention policy.
