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
D-Bus is an inter-process communication system required by XFCE to function correctly. The dbus daemon is started explicitly in the container entrypoint before xrdp, ensuring that XFCE desktop sessions initialize properly.

### PAM (Pluggable Authentication Modules)
PAM is the Linux authentication framework used by xrdp to verify users and manage sessions. A custom PAM configuration (`xrdp-sesman`) and a session script (`create-user.sh`) enable automatic Linux user creation at login time, without hardcoding any users in the image.

### openssl
openssl is used inside `create-user.sh` to generate a secure SHA-512 password hash for dynamically created Linux users.

---

## Architecture Decisions

### Dynamic User Provisioning
Instead of hardcoding Linux users in the Docker image, users are created automatically when they first log in. The PAM session script `create-user.sh` is called by xrdp after successful authentication and creates the Linux account on demand. This allows any Keycloak-authenticated user to receive a personal Linux desktop session without pre-configuration.

### Horizontal Scalability
The desktop backend is deployed with a minimum of 3 Kubernetes replicas across different worker nodes. A Horizontal Pod Autoscaler (HPA) automatically scales between 3 and 5 replicas based on CPU utilization. This directly fulfills the assignment requirement for linear scalability of Layer 4.

### Health Monitoring
The deployment includes readiness and liveness probes on TCP port 3389. The readiness probe ensures traffic is only sent to pods where xrdp is fully started. The liveness probe automatically restarts pods where xrdp has crashed.

### Credential Management
No passwords are hardcoded in the Docker image. The desktop user password is stored in a Kubernetes Secret (`desktop-secret`) and injected into the container at runtime via environment variables.

---

## System Integration

The desktop backend is deployed in the `backend` namespace and communicates internally with the Guacamole service via Kubernetes DNS.

Interaction flow:
Browser → Ingress → Guacamole → guacd → desktop-service → Desktop pod

The desktop container exposes the RDP service on port 3389. Guacamole connects to `desktop-service.backend.svc.cluster.local:3389` to establish remote desktop sessions.

---

## Role in the System

The desktop backend is the runtime execution layer of the system. It provides isolated Linux desktop instances that users access through their browser. Each pod represents an independent desktop environment, allowing the system to support multiple concurrent users and scale horizontally.