# Setup Documentation

## Overview

This document describes the research, technology choices, and setup decisions for the desktop backend layer of Group 7.

The desktop backend provides containerized Linux desktop environments accessible through a web browser via Apache Guacamole and xrdp.

---

## Core Technologies

### Debian 13
Debian 13 is used as the base Linux distribution for the desktop container. It provides stability, package availability, and compatibility with the required desktop tools. It is also the required base image specified in the project assignment.

### XFCE
XFCE is a lightweight Linux desktop environment. It is suitable for container-based desktops because it requires fewer resources than heavier desktop environments such as GNOME or KDE.

### xrdp
xrdp is a service that enables Remote Desktop Protocol (RDP) access to Linux systems. Within this project, xrdp provides remote graphical access to the XFCE desktop environment running inside the container. It acts as a communication bridge between the desktop backend and the Guacamole access layer.

### dbus
D-Bus is an inter-process communication system required by XFCE to function correctly. The `dbus-x11` package is installed in the image so that a per-session D-Bus instance is started automatically by `startxfce4` when the XFCE session launches; `entrypoint.sh` itself does not start a dbus daemon explicitly.

### PAM (Pluggable Authentication Modules)
PAM is the Linux authentication framework used by xrdp to verify users and manage sessions. A custom PAM configuration (`xrdp-sesman`) includes a session script (`create-user.sh`) intended for automatic Linux user creation.

Note: in PAM, the `auth` phase (`common-auth`, which checks the account against `/etc/passwd`/`/etc/shadow`) always completes before the `session` phase (where `pam_exec` calls `create-user.sh`) begins. This means `create-user.sh` cannot create the Linux account in time for a user's *first* login attempt — authentication fails before the script ever runs. In the Kubernetes deployment, the actual user provisioning is done out-of-band by the `user-sync` component, which creates the Linux account ahead of the user's first RDP login. `create-user.sh` / `xrdp-sesman` are kept as a defensive fallback but are not the primary provisioning mechanism.

### openssl
openssl is used inside `create-user.sh` to generate a secure SHA-512 password hash for dynamically created Linux users.

---

## Architecture Decisions

### Dynamic User Provisioning
Instead of hardcoding Linux users in the Docker image, user accounts are provisioned without manual intervention. In Kubernetes, this is handled by the `user-sync` component, which creates each Keycloak user's Linux account inside the running desktop pods ahead of their first RDP login. The PAM session script `create-user.sh` (triggered via `xrdp-sesman`) exists as an additional, best-effort path, but — due to PAM's auth-before-session ordering — it cannot reliably create an account in time for a user's first login, so it should not be relied on as the primary provisioning mechanism.

### Horizontal Scalability
The desktop backend is deployed with a minimum of 3 Kubernetes replicas across different worker nodes. A Horizontal Pod Autoscaler (HPA) automatically scales between 3 and 5 replicas based on CPU utilization. This directly fulfills the assignment requirement for linear scalability of Layer 4.

### Health Monitoring
The deployment includes readiness and liveness probes that check whether the `xrdp-sesman` process is running (`pgrep -x xrdp-sesman`), rather than only checking that TCP port 3389 is open. A TCP-only check would not detect a crashed `xrdp-sesman`, since `xrdp` can keep the port open even after the session manager has died. The readiness probe ensures traffic is only sent to pods where the session manager is up. The liveness probe automatically restarts pods where it has crashed.

### Credential Management
No passwords are hardcoded in the Docker image. The fallback `desktopuser` account's password is stored in a Kubernetes Secret (`desktop-secret`) and injected into the container at runtime via environment variables; the manifest ships with a placeholder value that must be overwritten before a real deployment.

Note: this only covers the fallback account created by `entrypoint.sh`. Linux accounts for OIDC-authenticated users are created by the `user-sync` component (outside this layer), which currently sets each user's Linux password equal to their username. That is a known weakness of the overall login flow, not something this layer can fix on its own.

---

## System Integration

The desktop backend is deployed in the `backend` namespace and communicates internally with the Guacamole service via Kubernetes DNS.

Interaction flow:
Browser → Ingress → Guacamole → guacd → desktop-service → Desktop pod

The desktop container exposes the RDP service on port 3389. Guacamole connects to `desktop-service.backend.svc.cluster.local:3389` to establish remote desktop sessions.

---

## Role in the System

The desktop backend is the runtime execution layer of the system. It provides isolated Linux desktop instances that users access through their browser. Each pod represents an independent desktop environment, allowing the system to support multiple concurrent users and scale horizontally.