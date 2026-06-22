# Deployment

## 1. Purpose

This document describes the deployment of the Guacamole layer within the Kubernetes-based system.

The goal of this deployment is to provide a browser-accessible interface for remote desktop connections, forming the access layer of the overall architecture.

---

## 2. Components

The Guacamole layer consists of two main components:

* guacd — proxy daemon responsible for handling remote desktop protocols
* guacamole — web application providing browser-based access

Both components are deployed as separate services to ensure modularity and scalability.

---

## 3. Deployment Structure

All Kubernetes manifests related to this layer are located in:

`k8s/backend/guacamole/`

The structure includes:

* guacd-deployment.yaml
* guacd-service.yaml
* guacd-hpa.yaml
* guacamole-deployment.yaml
* guacamole-service.yaml
* guacamole-hpa.yaml
* guacamole-db-secret.yaml
* guacamole-configmap.yaml

This separation allows independent configuration and management of each component.

---

## 4. Namespace

The deployment is executed in the `backend` namespace.

This aligns the Guacamole layer with the backend infrastructure of the system and ensures logical grouping of related services.

---

## 5. Kubernetes Resources

### 5.1 guacd

The guacd component is deployed using a Kubernetes Deployment.

It runs as a container responsible for handling remote desktop protocol communication.

A corresponding Service exposes guacd internally on port `4822`.

A HorizontalPodAutoscaler (guacd-hpa) manages automatic scaling between 2 and 5 replicas based on CPU utilization at 70%.

Readiness and liveness probes are configured on TCP port 4822 to ensure traffic is only routed to healthy guacd instances and that unresponsive pods are automatically restarted.

---

### 5.2 guacamole

The Guacamole web application is deployed as a Kubernetes Deployment.

It provides the user interface accessible through a browser.

A Service exposes the application internally on port `8080`.

A HorizontalPodAutoscaler (guacamole-hpa) manages automatic scaling between 2 and 5 replicas based on CPU utilization at 70%.

Readiness and liveness probes are configured on HTTP path `/guacamole/` to ensure traffic is only routed to fully started pods.

---

## 6. Internal Communication

The Guacamole application communicates with guacd via Kubernetes DNS.

The following environment variables are used:

* `GUACD_HOSTNAME=guacd`
* `GUACD_PORT=4822`

This enables service discovery without relying on static IP addresses.

The desktop backend is accessed through the Kubernetes Service:

`desktop-service:3389`

The connection is resolved dynamically using Kubernetes internal networking.

---

## 7. Browser Access

The Guacamole web interface is exposed through Kubernetes Ingress and can be accessed via:

`http://hello.local/guacamole/`

Ingress routing forwards requests to the Guacamole service and enables integration with the authentication layer.

For development and troubleshooting purposes, local access through port-forwarding is also available:

`kubectl port-forward svc/guacamole-service 8081:8080 -n backend`

The interface can then be accessed via:

`http://localhost:8081/guacamole/`

---

## 8. Deployment Execution

The deployment was executed using the following command:

`kubectl apply -f k8s/backend/guacamole/`

This command created all required Kubernetes resources within the cluster.

---

## 9. Result

After deployment:

* both guacd and guacamole pods are running
* services are successfully created
* internal communication between components is established
* browser-based access is available
* ingress routing is configured
* the system is ready for desktop integration

---

## 10. Authentication and Database Integration

The Guacamole deployment is integrated with Keycloak through OpenID Connect (OIDC) authentication.

User authentication is handled by Keycloak, while Guacamole stores connection information, permissions, and access control data in a dedicated PostgreSQL database.

The deployment uses:

* Keycloak for identity management
* PostgreSQL for Guacamole users, connections, and permissions
* OIDC integration between Keycloak and Guacamole

Database credentials are provided through Kubernetes Secrets.

This architecture replaces the earlier static authentication approach and provides a scalable authentication solution.

---

## 11. User Permissions and Connection Management

User permissions and desktop connections are stored in the Guacamole PostgreSQL database.

The database contains:

* users
* connection definitions
* connection parameters
* access permissions

This approach allows user and connection management without modifying Kubernetes ConfigMaps or restarting containers.

A demonstration user is provided for testing purposes:

* testuser

The corresponding desktop connection is configured through the Guacamole database and assigned using database-based permissions.

---

## 12. Integration with Desktop Deployment

The Guacamole deployment is integrated with the desktop backend deployment via Kubernetes Services.

The target service is:

`desktop-service` (port `3389`)

The connection is resolved using Kubernetes internal DNS:

`desktop-service.backend.svc.cluster.local`

This ensures that the Guacamole layer can dynamically connect to the desktop backend without hardcoded IP addresses.

---

## 13. Scalability and Availability

Both Guacamole and guacd are configured for horizontal scaling using HorizontalPodAutoscalers.

Guacamole scales between 2 and 5 replicas and guacd scales between 2 and 5 replicas, both triggered at 70% average CPU utilization. This ensures that the protocol proxy layer scales in proportion to the web application layer and does not become a bottleneck under load.

Kubernetes Services provide load balancing across all running replicas for both components.

Health probes on both deployments ensure that traffic is only routed to ready pods and that unresponsive pods are automatically restarted without manual intervention.

This architecture improves availability and prepares the system for larger workloads and multi-user environments.

---

## 14. Conclusion

The Guacamole layer was successfully deployed in the Kubernetes environment.

The deployment provides browser-based remote desktop access through Guacamole and guacd while supporting integration with the desktop backend, PostgreSQL-based connection management, and Keycloak OpenID Connect authentication.

Ingress-based routing enables centralized browser access, while Kubernetes Deployments provide scalability and high-availability capabilities.

The system is prepared for multi-instance deployment, authentication workflows, and further availability testing in later project stages.