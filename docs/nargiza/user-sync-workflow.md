# Automatic User Provisioning Workflow

## Overview

This document describes how automatic user provisioning works in the project.

The requirement was that a user created in Keycloak should be able to log in and
get a working desktop session without any manual step in between.

That means the system should not require:

- manually creating a Linux account in the desktop container
- manually creating the user in Guacamole
- manually assigning the desktop connection for every new user

The final solution uses Keycloak as the source of users, Guacamole OIDC groups
for access, and a continuously running `user-sync` Deployment for Linux account
creation inside desktop pods.

---

# Requirement

The professor asked for an automatic flow:

```text
Create user in Keycloak -> user can log in -> user gets desktop session
```

The expected result is that the user can access the desktop through Guacamole
without manual provisioning after the Keycloak user is created.

---

# First Attempt: PAM

## Idea

The first idea was based on PAM because it is involved in Linux login handling.

A teammate implemented a PAM-based approach in:

```text
backend/desktop/xrdp-sesman
```

The idea was to call a user creation script through `pam_exec`.

The PAM configuration included:

```text
#%PAM-1.0
auth     required  pam_env.so readenv=1
@include common-auth
@include common-account
@include common-password
@include common-session
session  optional  pam_exec.so /usr/local/bin/create-user.sh
```

The script was:

```text
create-user.sh
```

---

## Why PAM Did Not Work

PAM processes a login in phases:

```text
auth -> account -> session
```

The problem was the order.

The Linux user did not exist yet when the login started. During the `auth`
phase, `pam_unix` checks the user against `/etc/passwd` and `/etc/shadow`.

Because the user did not exist, authentication failed immediately.

Guacamole showed an error like:

```text
Performing login request for user1
User does not exist, or could not be authenticated
```

The `create-user.sh` script was attached to the `session` phase. But the
`session` phase only runs after `auth` and `account` succeed.

So for a new user, PAM never reached the script.

This was not just a small configuration typo. It was an ordering problem:

```text
the account creation was placed after the point where PAM already rejected the login
```

---

## Current Status of `create-user.sh`

The script still exists in the desktop image, but it is not the main solution
for new Keycloak users.

It can still be useful as a fallback for edge cases, for example if a user
already exists but has a UID or home directory issue.

It is not used to create genuinely new Linux accounts during first login,
because PAM cannot reach the script before authentication fails.

---

# Solution Options

## General Direction

Since PAM could not create the user early enough, the solution moved to
proactive provisioning.

Instead of waiting for the first login attempt, the system creates the required
Linux accounts before the user logs in.

The source of truth remains Keycloak.

---

# Variant 1: CronJob

## How It Worked

The first working version used a Kubernetes CronJob.

The CronJob ran every minute and did the following:

1. requested an admin token from Keycloak
2. listed users from the `group7` realm
3. inserted users into Guacamole's database
4. executed commands inside desktop pods to create matching Linux users

---

## Problems with the CronJob Version

The CronJob worked, but it had practical downsides.

### Tool Installation Overhead

The job used an `alpine:3.19` image.

The image did not already contain all required tools, so every run had to install
tools again, including:

- `curl`
- `jq`
- `kubectl`

This added startup overhead to every sync cycle.

---

### Delay Before Provisioning

The CronJob ran once per minute.

That meant a newly created Keycloak user could wait up to 60 seconds before the
Linux account existed in the desktop pods.

---

### Risk of Being Killed Mid-Sync

Each job had a deadline.

If a run was slow, the job could be killed while provisioning was still in
progress. That could leave the system in a partially synchronized state.

---

### Old Guacamole User Insert Logic

The first CronJob version inserted each Keycloak user directly into
Guacamole's database.

This worked, but it duplicated identity data that Keycloak already owned.

It also created a cleanup problem:

```text
If a user is deleted from Keycloak, the matching Guacamole entity also has to be cleaned up.
```

This added another failure case.

---

# Variant 2: Continuous User-Sync Deployment

## Final Approach

The CronJob was replaced with a continuously running Kubernetes Deployment.

The current implementation is located in:

```text
backend/user-sync/
```

The Kubernetes manifest is:

```text
k8s/auth/user-sync-deployment.yaml
```

The image is:

```text
user-sync:1.0
```

---

## Why the Deployment Is Better

The Deployment version solves the main CronJob issues.

| CronJob problem | Deployment solution |
|---|---|
| Tools installed on every run | Tools are baked into the custom image |
| Runs only once per minute | Sync loop runs every 30 seconds |
| Job deadline can kill a run | No per-run job deadline |
| Harder to monitor long-running state | Readiness probe checks sync freshness |

---

## Custom Image

The custom image includes the required tools at build time:

- `curl`
- `jq`
- `bash`
- `kubectl`

This removes the repeated installation overhead from the old CronJob version.

---

## Sync Loop

The sync script runs continuously.

The interval is:

```text
30 seconds
```

Expected log output:

```text
[sync] Cycle done, sleeping 30s...
```

---

## Readiness Probe

The Deployment uses a readiness check based on:

```text
/tmp/last-successful-sync
```

The sync loop updates this file after a successful cycle.

The readiness probe checks that the file is fresh. In the current setup, it
expects the last successful sync to be within the last 2 minutes.

This helps Kubernetes detect a stuck sync loop.

---

# Guacamole User Handling

## Old Approach

The earlier implementation inserted every Keycloak user into the
`guacamole_entity` table directly.

That was later removed.

---

## Current Approach: `all-users` Group

The current implementation uses a group-based Guacamole access model.

The SQL setup file:

```text
sql/guacamole-setup.sql
```

creates a single Guacamole group:

```text
all-users
```

This group is granted `READ` permission on the shared desktop connection.

On the Keycloak side the mechanism is a **default group**: the realm defines
the group `/all-users` and lists it under `defaultGroups`, so every newly
created user joins it automatically. A group membership protocol mapper on the
`guacamole` client exposes the membership through the OIDC `groups` claim.

Important: this must be a group, not a role. An earlier variant placed an
`all-users` realm role inside the default role composite, but composite roles
never reach the `groups` claim, so access silently worked only for users with
a manually assigned role. The default group does not have this limitation.

At login time, Guacamole reads the group information from the OIDC token. The
Guacamole deployment sets `POSTGRESQL_AUTO_CREATE_ACCOUNTS: "true"`, so the
JDBC extension creates a database row for each SSO user on first login —
without it, Guacamole refuses to authorize users that have no database entry,
regardless of the groups in the token.

Because of this:

- users do not need to be manually inserted into `guacamole_entity`
- stale Guacamole user entities do not need to be cleaned up after Keycloak user deletion
- Keycloak remains the source of truth for users and groups

---

## What `sync.sh` Does Now

The current `sync.sh` only provisions Linux users in the desktop pods.

It no longer needs to pre-insert every Keycloak user into Guacamole.

The old database trigger is removed by:

```text
DROP TRIGGER IF EXISTS auto_grant_on_user_create
```

This cleanup is kept in `guacamole-setup.sql` because it removes the older
per-user database trigger that was used before the group-based solution.

---

# Credential Handoff

## Demo Credential Contract

The Guacamole RDP connection is configured so that Guacamole sends:

```text
${GUAC_USERNAME}
```

as the RDP username.

For the course project, the password is also set to the username.

Because of that, `sync.sh` creates Linux accounts with:

```bash
echo "$USERNAME:$USERNAME" | chpasswd
```

So for a user named:

```text
user1
```

the Linux password is also:

```text
user1
```

---

## Security Note

This is only a demo/course-project credential contract.

It is not a production security pattern.

In a real deployment, Linux desktop authentication should be connected to a real
identity backend, for example:

- LDAP
- SSSD
- Kerberos
- another central identity provider

The username-as-password rule is used only to make the project flow testable in
a local Kubernetes environment.

---

# Bug Found During Testing: `kubectl` In-Cluster Discovery

## Problem

During testing, `kubectl` commands inside the running `user-sync` pod failed.

The failing commands included:

- `kubectl get pods`
- `kubectl exec`

The error was:

```text
dial tcp [::1]:8080: connect: connection refused
```

This usually means that `kubectl` is not using the in-cluster Kubernetes API
server configuration and is falling back to a local default address.

---

## Cause

The problem was caused by the flag:

```text
--request-timeout=15s
```

With the used `kubectl` client version, this flag caused problems during
in-cluster config resolution. As a result, `kubectl` lost the API server address
and tried to connect to:

```text
[::1]:8080
```

---

## Fix

The fix was to remove `--request-timeout` from all `kubectl` calls in:

```text
sync.sh
```

After removing the flag, the same commands worked from inside the running pod.

The issue was confirmed by testing both versions directly inside the pod:

- with `--request-timeout`: failure
- without `--request-timeout`: success

---

# RBAC

## Overview

The `user-sync` pod runs in the `auth` namespace but needs to manage users
inside desktop pods in the `backend` namespace.

For this, cross-namespace RBAC is required.

---

## Resources

| Resource | Namespace | Purpose |
|---|---|---|
| `ServiceAccount` `user-sync-sa` | `auth` | Identity used by the sync pod |
| `Role` `user-sync-desktop-exec` | `backend` | Allows listing pods and executing commands in desktop pods |
| `RoleBinding` `user-sync-pod-exec` | `backend` | Binds the `auth` ServiceAccount to the backend Role |

---

## Why This Is Needed

The sync pod must be able to:

- list desktop pods
- execute commands inside desktop pods
- create Linux users inside each desktop pod
- keep UID and home directory ownership consistent across replicas

Without this RBAC setup, the sync pod cannot provision Linux users in the
desktop namespace.

---

# Validation

## Test Users

The following test users were created in Keycloak:

- `user1`
- `user2`
- `user3`

---

## Linux User Verification

The users were checked inside every desktop pod.

Example commands:

```bash
kubectl exec -n backend <desktop-pod-name> -- id user1
kubectl exec -n backend <desktop-pod-name> -- getent passwd user1
```

Expected result:

- the Linux user exists in each desktop pod
- the same UID is used across pods
- this keeps NFS-backed home directory ownership consistent

---

## Guacamole Access Verification

The user logged in through Guacamole using the OIDC flow.

Expected result:

- Keycloak authenticates the user
- Guacamole receives the OIDC token
- the `all-users` group is available through the token
- Guacamole grants access to the shared desktop connection

---

## RDP Login Verification

The user opened the desktop session through Guacamole.

Expected result:

- Guacamole sends the username to the RDP connection
- the Linux account exists in the desktop pod
- the username-as-password demo contract works
- the desktop session opens successfully

This confirms the full chain:

```text
Keycloak user -> OIDC group -> Guacamole access -> Linux account -> RDP session
```

Note: each user can hold only one active desktop session at a time
(`max_connections_per_user = 1` in `sql/guacamole-setup.sql`). A second login
attempt by the same user shows Guacamole's "maximum number of simultaneous
connections" message until the first session is closed. Parallel access is
tested with different users, not with several windows of the same user.

---

# Final Workflow

The final automatic provisioning workflow is:

```text
1. User is created in Keycloak
2. User automatically joins the default group /all-users
3. user-sync reads users from Keycloak every 30 seconds
4. user-sync creates matching Linux users inside desktop pods
5. User opens Guacamole
6. Guacamole redirects to Keycloak
7. Keycloak authenticates the user
8. Guacamole reads the OIDC group claim
9. Guacamole grants access to the shared desktop connection
10. Guacamole connects to the desktop pod through RDP
```

No manual Linux user creation or manual Guacamole user creation is required.

---

# Summary

The automatic provisioning workflow was implemented in two iterations.

The PAM approach failed because the Linux user had to exist before PAM reached
the session phase. The CronJob approach worked, but had delay and overhead. The
final solution is a continuously running `user-sync` Deployment with a custom
image and a 30-second sync loop.

Guacamole access is now handled through the `all-users` OIDC group instead of
manual per-user database inserts. The sync service only creates Linux users in
desktop pods.

This satisfies the requirement that a new Keycloak user can log in and get a
working desktop session without manual steps in between.
