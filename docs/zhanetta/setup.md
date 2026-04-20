# Setup Documentation (Week 1)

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
xrdp provides Remote Desktop Protocol (RDP) access to the Linux desktop.
It allows Guacamole to connect to the desktop backend using the RDP protocol.