# Authentication Testing

## Overview

This document describes how the authentication setup was tested.

The tests cover:

- Keycloak login
- Keycloak and Guacamole integration through OIDC
- Keycloak high availability
- cluster communication with `jdbc-ping`
- sticky sessions
- user synchronization into Guacamole and desktop pods

The current automated checks are located in:

```text
tests/auth/test-auth.sh
.gitea/workflows/auth-tests.yaml
```

Some earlier manual tests used local port-forwarding with `localhost:8080` and
`localhost:8081`. The current ingress-based setup uses the configured hosts such
as `keycloak.local` and `hello.local`. Keycloak can also expose local HTTPS
through a self-signed development certificate when
`scripts/setup/generate-keycloak-tls.sh` has created `auth/keycloak-tls-secret`.

---

# Keycloak Login Testing

## Overview

The first test checks whether users can log in through Keycloak and whether
invalid credentials are rejected.

Keycloak is the central identity provider, so this step verifies the base
authentication layer before testing Guacamole integration.

---

## Test Environment

For local testing, Keycloak can be accessed with port-forwarding:

```bash
kubectl port-forward -n auth svc/keycloak-service 8080:8080
```

Keycloak can then be opened at:

```text
http://localhost:8080
```

The account page for the `group7` realm can be opened at:

```text
http://localhost:8080/realms/group7/account
```

---

## Successful Login Test

Test:

- log in with a valid Keycloak user, for example `nargiza`

Expected result:

- login succeeds
- the user is authenticated
- the account page can be opened

---

## Failed Login Test

Test:

- log in with a wrong password

Expected result:

- login fails
- Keycloak rejects the credentials
- access is not granted

---

## Multiple User Test

Test:

- log in with different users, for example `zhanetta` and `altynai`

Expected result:

- both users can log in independently
- sessions are handled separately
- one user's login does not break another user's session

---

## Role Verification

Test:

- check the assigned roles in the `group7` realm

Expected result:

| User | Expected role |
|---|---|
| `nargiza` | `admin` |
| `zhanetta` | `admin` |
| `altynai` | `user` |
| `faby` | `user` |
| `mounir` | `admin` |

This confirms that the basic role model is available for later authorization
logic.

---

## Summary

The Keycloak login tests verify that:

- valid users can log in
- wrong passwords are rejected
- multiple users can use the system
- configured roles are assigned correctly

---

# Keycloak and Guacamole Integration Testing

## Overview

This test checks whether Guacamole correctly delegates authentication to
Keycloak through OpenID Connect.

The goal is that users log in with Keycloak credentials and do not need separate
local Guacamole passwords.

---

## Test Environment

For local testing, both services can be accessed through port-forwarding:

```bash
kubectl port-forward -n auth svc/keycloak-service 8080:8080
```

```bash
kubectl port-forward -n backend svc/guacamole-service 8081:8080
```

URLs:

```text
Keycloak:   http://localhost:8080
Guacamole:  http://localhost:8081/guacamole/
```

For ingress-based testing, Guacamole can be accessed through the configured host,
for example:

```text
http://hello.local/guacamole/
```

---

## Redirect Test

Test:

- open Guacamole in the browser

Expected result:

- Guacamole redirects the user to the Keycloak login page
- the user cannot access Guacamole directly without authentication

---

## Successful OIDC Login Test

Test:

- log in with a valid Keycloak user, for example `nargiza`

Expected result:

- Keycloak accepts the login
- the user is redirected back to Guacamole
- Guacamole grants access without asking for a local password

---

## Failed OIDC Login Test

Test:

- log in with wrong credentials

Expected result:

- Keycloak rejects the login
- Guacamole access is denied

---

## Multiple User Test

Test:

- log in with different users, for example `altynai` and `zhanetta`

Expected result:

- both users can authenticate through Keycloak
- Guacamole receives separate sessions
- sessions do not conflict with each other

---

## Access Control Test

Test:

- try to open Guacamole without logging in

Expected result:

- direct access is not possible
- Guacamole redirects the user to Keycloak

---

## Realm Import and Redeployment Test

A redeployment test was performed to check that the Keycloak configuration can
be restored from the Kubernetes manifests.

Tested steps:

- delete and recreate the Keycloak deployment
- apply the realm ConfigMap
- restart Keycloak
- check whether the realm is imported again on startup

Expected result:

- the `group7` realm is available
- the `guacamole` OIDC client is available
- manual recreation of the realm and client is not needed for a fresh setup

Note:

Keycloak imports the realm only when the realm does not already exist. If the
realm already exists, startup import is skipped by design.

---

## Summary

The Guacamole integration tests verify that:

- Guacamole redirects users to Keycloak
- users authenticate through Keycloak
- invalid credentials are rejected
- Guacamole does not require local passwords
- the realm and OIDC client can be restored from manifests in a fresh setup

---

# Keycloak High-Availability Testing

## Overview

This section checks whether the Keycloak high-availability setup works as
expected.

The setup includes:

- multiple Keycloak replicas
- HPA-based scaling
- Infinispan distributed cache
- `jdbc-ping` cluster discovery through PostgreSQL
- sticky sessions
- optional local TLS for `keycloak.local`
- NetworkPolicy rules for cluster communication

---

## Keycloak Ingress TLS Verification

This test checks only the Keycloak ingress TLS configuration. It does not change
the Guacamole OIDC issuer or redirect scheme.

Generate the local certificate if it does not exist:

```bash
bash scripts/setup/generate-keycloak-tls.sh
```

Check the Secret:

```bash
kubectl get secret keycloak-tls-secret -n auth
```

Expected result:

- `keycloak-tls-secret` exists in the `auth` namespace

Check the ingress:

```bash
kubectl get ingress keycloak-ingress -n auth -o yaml
```

Expected result:

- `spec.tls.hosts` contains `keycloak.local`
- `spec.tls.secretName` is `keycloak-tls-secret`
- `nginx.ingress.kubernetes.io/ssl-redirect` is `"false"`

Check the HTTPS route:

```bash
curl -k -I https://keycloak.local/auth/
```

Expected result:

- Keycloak responds over HTTPS
- the response is a redirect or a Keycloak page response
- the browser shows a certificate warning because the certificate is self-signed

The `-k` option is used only for this local test because the certificate is not
signed by a public certificate authority.

---

## HPA Verification

Command:

```bash
kubectl get hpa -n auth
```

Expected result:

- `keycloak-hpa` exists
- minimum replicas: `2`
- maximum replicas: `5`
- target CPU utilization: `80%`

The real HPA value is taken from `k8s/auth/keycloak/keycloak-hpa.yaml`, where
`averageUtilization` is set to `80`.

---

## Pod Verification

Command:

```bash
kubectl get pods -n auth
```

Expected result:

- at least 2 Keycloak pods are running
- the pods are in `Running` state
- the pods are ready to serve requests

---

## Cluster Discovery Verification

The current setup uses `jdbc-ping`, not Kubernetes DNS discovery.

Cluster discovery is done through PostgreSQL. Because of this, the old
headless-service/DNS-discovery explanation is not used as the main verification
point anymore.

Command:

```bash
kubectl logs -n auth -l app=keycloak --tail=200 | grep -i cluster
```

Expected result:

- Keycloak pods join the same Infinispan cluster
- cluster activity is visible in the logs
- session cache is shared between replicas

---

## Cluster Port Verification

Keycloak cluster communication requires more than one port.

The NetworkPolicy must allow traffic between Keycloak pods on:

| Port | Purpose |
|---|---|
| `7800` | main JGroups cluster channel |
| `57800` | FD_SOCK2 failure detection |

Check NetworkPolicy:

```bash
kubectl get networkpolicy -n auth
```

For debugging inside a Keycloak pod:

```bash
kubectl exec -n auth <keycloak-pod-name> -- cat /proc/net/tcp6
```

Expected result:

- port `57800` can be seen as `E1C8` in `/proc/net/tcp6`
- this confirms that the additional failure-detection port is used
- NetworkPolicy allows both `7800` and `57800` between Keycloak pods

This was an important debugging result because allowing only `7800` was not
enough for stable cluster failure detection.

---

## Database Pool Verification

Keycloak uses PostgreSQL both for its normal data and for `jdbc-ping` discovery.

The database connection pool is limited with:

```text
KC_DB_POOL_MAX_SIZE=10
```

Expected result:

- each Keycloak pod can use up to 10 database connections
- with 5 replicas, Keycloak should use about 50 connections at most
- this reduces the risk of exhausting PostgreSQL connections during scaling

This value should be checked in the Keycloak deployment environment variables.

---

## Sticky Session Verification

Test:

- log in through Keycloak
- inspect the browser cookies

Expected result:

- a route/sticky-session cookie is present
- requests from the same browser are usually routed to the same Keycloak pod
- normal browser sessions are stable

Sticky sessions improve session stability, while the distributed cache still
allows failover between replicas.

---

## Session Consistency Test

Test:

- open Guacamole in Browser A
- log in with a valid Keycloak user
- open Guacamole in Browser B
- log in with the same or another valid Keycloak user

Expected result:

- both sessions authenticate successfully
- Keycloak handles both browser sessions without errors
- users are not forced to log in again between normal requests

---

## Keycloak Pod Restart Test

Test:

- delete the Keycloak pods and check whether Kubernetes recreates them

```bash
kubectl delete pod -n auth -l app=keycloak --wait=false
```

Check pod recovery:

```bash
kubectl get pods -n auth -w
```

Expected result:

- replacement pods are created automatically
- the pods move from `ContainerCreating` to `Running`
- the cluster returns to 2 running replicas
- Keycloak becomes available again after the replacement pods start

Important note:

If all Keycloak pods are deleted at the same time, there may be a short
temporary interruption until the replacement pods start. Therefore, the test
proves automatic recovery, but it should not claim zero downtime for simultaneous
deletion of all Keycloak pods.

Example expected output:

```text
NAME                                    READY   STATUS              RESTARTS   AGE
keycloak-deployment-xxx                 0/1     ContainerCreating   0          5s
keycloak-deployment-yyy                 0/1     ContainerCreating   0          5s
keycloak-deployment-xxx                 1/1     Running             0          28s
keycloak-deployment-yyy                 1/1     Running             0          30s
```

---

## Validation Results

The high-availability tests verify that:

- Keycloak keeps at least 2 replicas running
- HPA can scale up to 5 replicas
- the HPA target CPU value is `80%`
- Keycloak replicas join the same Infinispan cluster
- `jdbc-ping` is used for cluster discovery through PostgreSQL
- ports `7800` and `57800` are allowed for cluster communication
- sticky sessions are configured
- the system recovers after pod restarts

---

## Summary

The high-availability setup was validated.

Keycloak runs with multiple replicas, uses `jdbc-ping` for discovery, shares
session state through Infinispan, and uses sticky sessions for more stable
browser sessions. The additional port `57800` is included because it is required
for FD_SOCK2 failure detection.

---

# User Synchronization Testing

## Overview

This section checks whether users from Keycloak are synchronized into Guacamole
and the desktop pods.

The user-sync component went through two versions:

1. CronJob-based sync
2. continuous Deployment-based sync with a custom image

The final implementation uses the Deployment-based version with a 30-second sync
loop.

---

## CronJob Verification

The first version used a CronJob.

Commands:

```bash
kubectl get cronjob -n auth
kubectl get jobs -n auth
```

Expected result:

- the CronJob exists
- a Job is created according to the schedule
- the Job completes successfully

Check logs:

```bash
kubectl logs -n auth job/<job-name>
```

Expected result:

```text
[sync] Done.
```

This version worked, but it installed tools again on every run and had a delay of
up to one minute.

---

## Custom User-Sync Deployment Verification

Command:

```bash
kubectl get pods -n auth -l app=user-sync
```

Expected result:

- the user-sync pod is running
- the pod has no unexpected restarts

Check logs:

```bash
kubectl logs -n auth -l app=user-sync -f
```

Expected result:

```text
[sync] Cycle done, sleeping 30s...
```

The log should appear repeatedly every 30 seconds.

---

## Guacamole Database Verification

Check that Keycloak users exist in the Guacamole database.

First get the database password from the Kubernetes Secret instead of writing it
directly in the command:

```bash
export PGPASSWORD=$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)
```

Then run the query:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c   "PGPASSWORD=$PGPASSWORD psql -h 127.0.0.1 -U postgres_user -d guacamole_db   -c \"SELECT name FROM guacamole_entity WHERE type = 'USER';\""
```

Expected result:

- Keycloak users are present in the `guacamole_entity` table
- users such as `nargiza`, `zhanetta`, `altynai`, `faby`, and `mounir` appear

If the Secret name is different in the actual deployment, use the Secret that
contains the Guacamole/PostgreSQL application password.

---

## Desktop Pod Linux User Verification

Check that Linux users were created inside desktop pods:

```bash
kubectl exec -n backend <desktop-pod-name> -- cat /etc/passwd | grep -v nologin
```

Expected result:

- Linux users matching the Keycloak usernames are present
- the users exist in each running desktop pod

---

## RBAC Verification

Check that the user-sync RBAC resources exist:

```bash
kubectl get serviceaccount user-sync-sa -n auth
kubectl get role desktop-pod-exec -n backend
kubectl get rolebinding user-sync-pod-exec -n backend
```

Expected result:

- the ServiceAccount exists in the `auth` namespace
- the Role exists in the `backend` namespace
- the RoleBinding allows the sync pod to list and exec into desktop pods

---

## Kubectl Timeout Fix Verification

The sync script should not use `--request-timeout` in the in-cluster `kubectl`
calls.

Reason:

`--request-timeout` caused problems with in-cluster API server discovery for the
client version used in the sync image.

Expected result:

- sync logs show successful repeated cycles
- no API discovery timeout errors appear
- users are synchronized every 30 seconds

---

## Validation Results

The user synchronization tests verify that:

- Keycloak users are created in Guacamole
- Linux users are created in desktop pods
- the sync loop runs every 30 seconds
- RBAC allows cross-namespace pod access
- invalid usernames are skipped without breaking the sync loop
- the Deployment-based sync is faster and cleaner than the old CronJob version

---

## Summary

The user synchronization setup was validated.

The final version uses a custom user-sync image running as a continuous
Deployment. It checks for users every 30 seconds and provisions them into
Guacamole and the desktop pods.
