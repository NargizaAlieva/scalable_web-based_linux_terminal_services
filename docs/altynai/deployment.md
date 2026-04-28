# Deployment

## 1. Purpose

This document describes the deployment of the Guacamole layer within the Kubernetes-based system.

The goal of this deployment is to provide a browser-accessible interface for remote desktop connections, forming the access layer of the overall architecture.

---

## 2. Components

The Guacamole layer consists of two main components:

- guacd — proxy daemon responsible for handling remote desktop protocols  
- guacamole — web application providing browser-based access  

Both components are deployed as separate services to ensure modularity and scalability.

---

## 3. Deployment Structure

All Kubernetes manifests related to this layer are located in:

k8s/backend/guacamole/

The structure includes:

- guacd-deployment.yaml  
- guacd-service.yaml  
- guacamole-deployment.yaml  
- guacamole-service.yaml  

This separation allows independent configuration and management of each component.

---

## 4. Namespace

The deployment is executed in the `backend` namespace.

This aligns the Guacamole layer with the backend infrastructure of the system and ensures logical grouping of related services.

---

## 5. Kubernetes Resources

### 5.1 guacd

The guacd component is deployed using a Kubernetes Deployment.

It runs as a container that manages remote desktop protocol communication.

A corresponding Service exposes guacd internally on port 4822.

---

### 5.2 guacamole

The Guacamole web application is deployed as a Kubernetes Deployment.

It provides the user interface accessible through a browser.

A Service exposes the application internally on port 8080.

---

## 6. Internal Communication

The Guacamole application communicates with guacd via Kubernetes DNS.

The following environment variables are used:

- GUACD_HOSTNAME = guacd  
- GUACD_PORT = 4822  

This enables service discovery without relying on static IP addresses.

---

## 7. Deployment Execution

The deployment was executed using the following command:

kubectl apply -f k8s/backend/guacamole/

This command created all required Kubernetes resources within the cluster.

---

## 8. Result

After deployment:

- both guacd and guacamole pods are running  
- services are successfully created  
- internal communication between components is established  

The system is ready for validation and browser-based access.

---

## 9. Conclusion

The Guacamole layer was successfully deployed in the Kubernetes environment.

This deployment establishes the foundation for remote desktop access and prepares the system for further integration with the desktop backend.

## 10. Configuration via ConfigMap

The Guacamole deployment uses a Kubernetes ConfigMap to provide runtime configuration.

The ConfigMap contains a `user-mapping.xml` file, which defines:

- user credentials
- connection parameters
- target RDP service

This configuration is mounted into the Guacamole container and used at runtime.

The use of ConfigMap allows dynamic configuration without rebuilding the container image.

## 11. Integration with Desktop Deployment

The Guacamole deployment is integrated with the desktop backend deployment via Kubernetes Services.

The target service is:

desktop-service (port 3389)

The connection is resolved using Kubernetes internal DNS:

desktop-service.backend.svc.cluster.local

This ensures that the Guacamole layer can dynamically connect to the desktop backend without hardcoded IP addresses.

## 12. Deployment Update in Week 3

In Week 3, the Guacamole deployment was extended to include a connection to the desktop backend.

This required:

- adding a ConfigMap with connection configuration
- mounting the configuration into the container
- ensuring communication with guacd and desktop-service

No changes to the container image were required, demonstrating the flexibility of Kubernetes-based configuration.