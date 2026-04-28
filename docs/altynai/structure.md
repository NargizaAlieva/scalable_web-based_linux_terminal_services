# Structure Documentation (Week 1)

## Overview

This document describes the architectural role and internal structure of the Guacamole layer in the project.

The Guacamole layer acts as the browser-based access layer between users and the remote desktop backend.

## Role in System Architecture

Within the overall system, the Guacamole layer is responsible for:

- receiving user access from the browser
- providing the web-based interface
- forwarding remote desktop communication through guacd
- connecting users to desktop sessions in the backend layer

This makes the layer a central integration point between external access and internal desktop services.

## Component Structure

The Guacamole layer consists of two main components:

### Guacamole Web Application

This component provides the user interface in the browser.
It is the visible entry point for users who want to access remote desktop sessions.

### guacd

This component acts as the protocol proxy.
It processes remote access communication and connects the Guacamole application to the target desktop backend.

## Communication Flow

The planned communication flow is:

Browser → Guacamole Web Application → guacd → Desktop Backend

The browser communicates with the Guacamole web interface.
The web application communicates internally with guacd.
guacd then connects to the target remote desktop backend using the required remote access protocol.

## Separation of Responsibilities

The architecture separates responsibilities clearly:

- Guacamole handles user-facing web access
- guacd handles protocol-level remote communication
- the backend desktop layer provides the actual Linux desktop session

This separation improves modularity and makes the system easier to deploy, test, and extend.

## Kubernetes-Oriented Structure

For deployment inside Kubernetes, the Guacamole layer is structured using:

- one Deployment for guacd
- one Service for guacd
- one Deployment for Guacamole
- one Service for Guacamole

This allows both components to communicate through Kubernetes internal networking while remaining logically separated.

## Week 1 Result

At the end of Week 1, the architecture of the Guacamole layer was defined and its role within the overall system was clarified.

This structural understanding is necessary before deployment and integration with the desktop backend.

---

# Structure Update (Week 3)

In Week 3, the planned Guacamole structure was extended with a basic RDP backend connection.

The communication flow was updated to:

Browser → Guacamole Web Application → guacd → desktop-service → XFCE Desktop

The desktop backend is accessed through the Kubernetes Service:

desktop-service:3389

A ConfigMap was added to provide the Guacamole connection configuration.

This confirms that the Guacamole layer is not only deployed as a separate component, but also structurally connected to the desktop backend through internal Kubernetes networking.