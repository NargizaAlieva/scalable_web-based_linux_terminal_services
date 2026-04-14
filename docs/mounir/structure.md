# Kubernetes Project Structure

## Overview

The k8s/ folder is organized by system layer.
Each top-level folder represents one logical part of the overall architecture and maps to a dedicated Kubernetes namespace.

This structure helps the team to keep deployments seperated, easier to understand, and easier to maintain.

---

## Folder Structure
```
k8s/
    ingress/
        nginx/
            deployment.yaml
            service.yaml
            ingress.yaml

    backend/
        guacamole/
            deployment.yaml
            service.yaml
        desktop/
            deployment.yaml
            
    auth/
        keycloak/
            deployment.yaml
            service.yaml

    db/
        postgres/
            deployment.yaml
            service.yaml
```

---

## Meaning of Each Folder

### ingress/

This folder contains resources related to incoming external traffic.

Namespace:

- ingress

Typical content:

- nginx Ingress Controller
- Ingress routing rules

Purpose:

- expose services to the outside
- route browser requests to internal services

---

### backend/

This folder contains the backend services of the terminal platform.

Namespace:

- backend

Typical content:

- Guacamole-related services
- desktop containers with Debian, xfce, and xrdp

Purpose:

- provide the actual remote desktop environment
- handle desktop access and session backends

---

### auth/

This folder contains authentication and identity-related services.

Namespace:

- auth

Typical content:

- Keycloak or Authentik deployments
- related services and configuration

Purpose:

- manage login
- handle authentication and user identity

---

### db/

This folder contains database services.

Namespace:

- db

Typical content:

- PostgreSQL deployment
- database service definitions

Purpose:

- store user data
- store session-related or application-related data

---

## Why This Structure Is Used

This structure provides:

- clear separation of responsibilities
- easier collaboration between team members
- consistent mapping between folders and namespaces
- better maintainability of Kubernetes manifests

---

## Team Usage

Each team member should place their Kubernetes manifests in the folder that matches their service layer.

Examples:

- Person 2 -> k8s/ingress/
- Person 3 -> k8s/backend/guacamole/
- Person 4 -> k8s/backend/desktop/
- Person 5 -> k8s/auth/ and k8s/db/

---

## Important Notes

- All resources must be deployed into the correct namespace
- Naming conventions and labels must follow the shared project standard
- Services should communicate through Kubernetes Services and DNS, not fixed IP addresses

---

