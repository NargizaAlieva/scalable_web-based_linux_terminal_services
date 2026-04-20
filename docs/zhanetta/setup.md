# Setup Documentation

## Overview

This documentation describes the research and preparation for the desktop backend layer of Group 7.

The purpose of this layer is to provide Linux desktop environments inside containers for later remote access through the system.

---

## Core Technologies

### Debian 13
Debian 13 is used as the base Linux distribution for the desktop container.
It provides stability, package availability, and compatibility with the required desktop tools.

### XFCE
XFCE is a lightweight Linux desktop environment.
It is suitable for container-based desktops because it requires fewer resources than heavier desktop environments.

### xrdp
xrdp is a service that enables Remote Desktop Protocol (RDP) access to Linux systems.
Within this project, xrdp is responsible for providing remote graphical access to the desktop environment running inside the container.
It acts as a communication bridge between the desktop backend and the Guacamole access layer.

---

## Planned Integration

The desktop backend is designed to operate as part of the backend layer within the overall system architecture.

It will be deployed in the `backend` namespace and will communicate internally with the Guacamole service.

The expected high-level interaction flow is:

Browser → Ingress → Guacamole → desktop container (via RDP)

The desktop container exposes the RDP service on port 3389, which will be used by Guacamole to establish remote desktop sessions.

This design ensures a clear separation of concerns:
- the desktop container provides the runtime environment
- Guacamole handles user access and session management

Such separation improves modularity, scalability, and maintainability of the system.

The desktop backend is designed as a reusable containerized runtime environment that supports multiple desktop instances and future scalability within the system.