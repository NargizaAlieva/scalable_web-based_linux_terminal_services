# Setup Documentation (Week 1)

## Overview

This documentation describes how to set up the Kubernetes cluster for Group 7.

The setup is designed to work on the required environment:

- Debian 13 (amd64)
- Docker Engine
- kind (Kubernetes in Docker)

---

## Prerequisites

Ensure the following tools are installed:

- Docker Engine
- kubectl
- kind

---

## Install Docker
```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg

sudo install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/debian/gpg | \
sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg

sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian trixie stable" | \
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

sudo systemctl start docker
sudo systemctl enable docker
```
Test:
```bash
docker run hello-world
```

---

## Install kubectl
```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/
```

---

## Install kind
```bash
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x ./kind
sudo mv ./kind /usr/local/bin/kind
```

---

## Create Kubernetes Cluster
```bash
kind create cluster --config k8s/kind-cluster.yaml
```

---

## Verify Installation
```bash
kubectl get nodes
kubectl get pods -A
```
Expected:
- 3 nodes (1 control-plane, 2 workers)
- system pods running

---

## Namespace Setup
```bash
kubectl create namespace ingress
kubectl create namespace backend
kubectl create namespace auth
kubectl create namespace db
```

Verify:
```bash
kubectl get namespaces
```

---

# Week 2 - Cluster Configuration & Templates

## Repository Structure

The Kubernetes resources are organized as follows:
```
k8s/
    base/
        templates/
        examples/
    ingress/
    backend/
    auth/
    db/
```

---

## Naming Conventions

All resources must follow these naming rules:

- Deployment: <app>-deployment
- Service: <app>-service
- ConfigMap: <app>-config
- Secret: <app>-secret

---

## Labels

All Kubernetes resources must include the following labels:

```yaml
app: <app-name>
tier: <frontend|backend|db|auth|ingress>
project: group7
```

---

## Base Templates

Reusable templates are provided in:

- k8s/base/templates/deployment.yaml
- k8s/base/templates/service.yaml

**These templates must be used by all team members for consistency !!!**

---

## Configuration Management

- ConfigMaps are used for non-sensitive configuration
- Secrets are used for credentials(e.g. passwords)

Examples are available in:

- k8s/base/examples/...

---

# Week 3 - Cluster Setup Extension

## Objective

The goal of Week 3 setup was to prepare the cluster for internal DNS testing and service-to-service communication.

---

## Existing Cluster

The Kubernetes cluster created in Week 1 and configured in Week 2 was reused.

No new cluster setup was required. 

---

## Namespaces

The following namespaces were used for testing:

- ingress
- backend
- auth
- db

All namespaces were verified to exist:
```bash
kubectl get namespaces
```

---

## Test Environment Preparation

To validate internal communication, test deployments were added in:

- k8s/base/examples/

These test services simulate communication between components of the system.

---

## Test Deployment Files

The following files were created:

- k8s/base/examples/test-backend.yaml
- k8s/base/examples/test-auth.yaml

These deployments are used only for testing DNS and service communicationl.

---

## Cluster Verification Before Testing

Before starting tests, the cluster state was verified:
```bash
kubectl get nodes
kubectl get pods -A
kubectl get svc -A
```

---

## Result

- Cluster is running correctly
- Namespaces are available
- Test environment prepared successfully

The system is ready for Deployment and Testing phases.

---

# Week 4 - Scaling Setup

## Objective
Prepare the Kubernetes cluster for scaling and stability testing.

---

## Scaling Test Resources
The following resources were created:

* Deployment: scaling-test-deployment
* Service: scaling-test-service
* Namespace: backend

---

## Deployment Configuration
The deployment was configured with multiple replicas:

```yaml
replicas: 2
``` 

This allows testing horizontal scaling and pod distribution

---

## Cluster Requirements

* Kubernetes cluster running (Week 1)
* Namespace configured (Week 1)
* Templates defined (Week 2)
* Service communication working (Week 3)

---

## Notes

* Scaling is only applied to stateless services
* Each deployment must define resources limits
* Services must use labels consistently

---

# Week 5 - Integration & Network Setup

## Objective
The objective of Week 5 was to support the integration of all Kubernetes services and validate internal communication between namespaces and services.

---

## Integration Environment
The following namespace were used during integration testing:

* backend
* auth
* db
* ingress

The cluster already contained:

* Guacamole frontend
* guacd backend service
* PostgresSQL database
* Authentication service
* Desktop backend containers
* Ingress services

---

## Debugging Tools

Temporary debugging containers were used to test DNS resolution and service connectivity.

### BusyBox Debug Pod
```bash
kubectl run debug-client \
  --image=busybox:1.36 \
  -it --rm \
  --restart=Never \
  -n backend -- sh
```

### Curl Debug Pod
```bash
kubectl run debug-client \
  --image=curlimages/curl \
  -it --rm \
  --restart=Never \
  -n backend -- sh
```

---

## DNS-Based Service Discovery

The Kubernetes DNS system was validated using:

```bash
nslookup <service-name>
```

Cross-namespace communication was tested using:
```bash
<service>.<namespace>.svc.cluster.local
```

Example:
```bash
postgres-service.db.svc.cluster.local
```

---

## Networking Validation

The following networking areas were validated:

* Kubernetes DNS resolution
* Cross-namespace communication
* Service endpoint configuration
* HTTP connectivity
* TCP connectivity
* Pod-to-service communication

---

## Notes

All integration tests were performed using Kubernetes Services and internal DNS names instead of fixed IP addresses.

---

## Additional Manual Setup Requirements

During the clean redeployment validation, additional setup dependencies were identified.

### Gucamole OIDC Secret

The Guacamole deployment requires a manually created Kubernetes Secret:

```bash


```

Without this Secret, the Guacamole pod enters:
```
CreateContainerConfigError
```

This Secret is required for the Keycloak OpenID Connect integration.

---

## Clean Redeployment Test

A full clean redeployment test was performed to validate that the entire platform can be recreated from the GitLab repository.

The following resources were removed:

- Deployments
- Services
- ConfigMaps
- Secrets

The platform was then redeployed using:

```bash
kubectl apply -R -f k8s/
``` 

---

## Redeployment Results

### Successful Validations

The following components worked correctly after redeployment:

- PostgreSQL deployment
- Kubernetes DNS
- Cross-namespace communication
- Service endpoint creation
- Backend service networking
- Ingress deployment

---

### PostgreSQL Connectivity Validation

Database connectivity from the auth namespace was validated using a temporary PostgreSQL client container.

Connection to:
```
postgres-service.db.svc.cluster.local
```

was successful.

---

### Identified Integration Issues

#### Missing OIDC Secret

The Guacamole deployment failed initially because the required Kubernetes Secret:

```
guacamole-oidc-secret
```

was not recreated automatically after cleanup.

The issue was resolved after manually recreating the Secret.

---

#### Keycloak Runtime Crash

The Keycloak deployment failed after redeployment.

Container logs showed a Java Runtime SIGILL crash:

```
SIGILL (0x4)
```

The issue appears to be related to JVM/runtime compatibility inside the Keycloak container image rather than Kubernetes networking or database connectivity.

---

## Conclusion 

The clean redeployment test confirmed that:

- Kubernetes networking functions correctly 
- DNS-based service discovery works
- Database communication works across namespaces
- The platform can mostly be recreated from GitLab manifests

The test also identified missing manual setup dependencies and a Keycloak runtime compatibility issue requiring furhter investigation.

---

