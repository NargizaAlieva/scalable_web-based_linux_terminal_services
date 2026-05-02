# Structure Documentation

## Overview

This document describes the architectural role and internal structure of the desktop backend layer in the project.

The desktop backend layer provides the Linux-based runtime environment in which remote desktop sessions are executed.

## Role in System Architecture

Within the overall system, the desktop backend layer is responsible for:

* providing containerized Linux desktop environments
* exposing remote desktop access through xrdp
* serving as the runtime target for Guacamole connections
* supporting future multi-instance desktop deployment

This makes the desktop backend a core execution layer of the system, where user desktop sessions actually run.

## Component Structure

The desktop backend currently consists of the following main components:

### Desktop Container Image

The desktop container image is based on Debian 13 and includes:

* XFCE as the desktop environment
* xrdp as the remote desktop access service
* supporting runtime configuration for desktop sessions

This image defines the software environment used for remote Linux desktop access.

### Kubernetes Deployment

The Deployment manages the lifecycle of desktop backend pods inside the Kubernetes cluster.

It ensures that the required desktop container is created and maintained.

### Kubernetes Service

The Service provides stable internal access to the desktop backend.

It allows other system components, especially Guacamole, to communicate with the desktop container through Kubernetes networking.

## Communication Flow

The system communication flow is defined as:

Browser → Ingress → Guacamole → guacd → Desktop Backend

Guacamole acts as a gateway between the browser and the desktop backend.

The `guacd` daemon handles the RDP connection to the desktop container on port 3389.

The desktop backend does not interact with the browser directly.


## Separation of Responsibilities

The architecture separates responsibilities clearly:

* the desktop backend provides the actual Linux desktop runtime
* Guacamole manages browser-based access and user session entry
* ingress handles external request routing
* other layers such as authentication and database services support identity and persistence

This separation improves modularity, maintainability, and scalability of the system.

## Kubernetes-Oriented Structure

For deployment inside Kubernetes, the desktop backend is organized using:

* one Dockerfile for the desktop container image
* one Deployment for managing desktop backend pods
* one Service for internal communication

These resources are placed in:

* `k8s/backend/desktop/`

and deployed into the:

* `backend` namespace

This structure keeps the desktop backend isolated from ingress, authentication, and database layers while maintaining clear integration points.

## Result of Week 2

At the end of Week 2, the structure of the desktop backend layer has been fully defined and successfully implemented within the Kubernetes environment.

The runtime role of the desktop backend, its communication path with the Guacamole layer, and its Kubernetes resource structure have been validated.

This confirms that the desktop backend is operational and ready for further integration and scaling in the next stages of the project.