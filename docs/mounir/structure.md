# Kubernetes Project Structure

## Overview

The `k8s/` folder is organized by system layer. Each top-level folder maps to one main part of the project and usually to one Kubernetes namespace.

This makes it easier for the team to keep files separated and to find the manifests that belong to one service.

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

- NGINX Ingress Controller
- ingress routing rules

Purpose:

- expose services to the browser
- route requests to internal services

---

### backend/

This folder contains the backend services of the terminal platform.

Namespace:

- backend

Typical content:

- Guacamole-related services
- desktop containers with Debian, XFCE and xrdp

Purpose:

- provide the remote desktop environment
- handle desktop access and session backends

---

### auth/

This folder contains authentication and identity-related services.

Namespace:

- auth

Typical content:

- Keycloak deployments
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
- store session and application data

---

## Why This Structure Is Used

This structure is used because it gives us:

- clear separation of responsibilities
- easier collaboration between team members
- consistent mapping between folders and namespaces
- easier maintenance of Kubernetes manifests

---

## Team Usage

Each team member should place their Kubernetes manifests in the folder that matches their service layer.

Examples:

- Faby -> `k8s/ingress/`
- Altynai -> `k8s/backend/guacamole/`
- Zhanetta -> `k8s/backend/desktop/`
- Nargiza -> `k8s/auth/` and `k8s/db/`

---

## Important Notes

- Deploy resources into the correct namespace.
- Follow the shared naming and label rules.
- Use Kubernetes Services and DNS instead of fixed IP addresses.

---
