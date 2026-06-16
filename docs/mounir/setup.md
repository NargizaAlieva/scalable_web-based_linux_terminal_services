# Setup Documentation (Week 1)

## Overview

This documentation describes how to set up the Kubernetes cluster for Group 7.

Cluster foundation and deployment standards were implemented and documented by Mounir.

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
kind create cluster --config infra/kind-cluster.yaml
```

---

## Verify Installation
```bash
kubectl get nodes
kubectl get pods -A
```
Expected:
- 4 nodes (1 control-plane, 3 workers)
- system pods running

---

## Namespace Setup
```bash
kubectl apply -f k8s/namespaces.yaml
```

Verify:
```bash
kubectl get namespaces
```

---

# Week 2 - Cluster Configuration & Templates

For the complete reproducible Debian 13 deployment flow, see:

- `docs/mounir/reproducible-debian13-deployment.md`

For the Mounir grading evidence matrix, see:

- `docs/mounir/mounir-requirements-matrix.md`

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
kubectl create secret generic guacamole-oidc-secret \

  --from-literal=OPENID_CLIENT_SECRET=<client-secret> \

  -n backend

```

Without this Secret, the Guacamole pod enters:
```
CreateContainerConfigError
```

This Secret is required for the Keycloak OpenID Connect integration.

---

## Missing Realm Import

After the clean redeployment, the expected Keycloak realm:
```
group7
```

was not available.

No realm export/import configuration file was found under:
```
k8s/auth/
```

This means the Keycloak authentication configuration is currently not fully reproducible from GitLab manifests and requires manual recreation or future realm export integration.

---

# Week 6 - Setup Guide

## Objective

This setup describes how the high availability validation was performed by simulating a worder node failure in the Kubernetes cluster.

---

## Verify Cluster Nodes

Check available nodes:

```bash
kubectl get nodes -o wide
```

---

## Verify Running Pods

Check all running pods:

```bash
kubectl get pods -A -o wide
```

---

## Simulate Worker Node Failure

Discable scheduling on the worker node:

```bash
kubectl cordon group7-cluster-worker
```

Drain the worker node:

```bash
kubectl drain group7-cluster-worker \

  --ignore-daemonsets \

  --delete-emptydir-data
```

This evicts all running application pods from the node.

---

## Verify Pod Rescheduling

After draining, Kubernetes automatically reschedules the affected pods onto the remaining available worker node.

Check the update pod placement:

```bash
kubectl get pods -A -o wide
```

---

## Restore Worker Node

Re-enable scheduling on the worker node:

```bash
kubectl uncordon group7-cluster-worker
```

Verify node status:

```bash
kubectl get nodes
```

---

## Internal Service Validation

Create a temporary curl test client:

```bash
kubectl run ha-test-client \

  --image=curlimages/curl \

  -it --rm \

  --restart=Never \

  -n backend -- sh
```

Test Guacamole availability:

```bash
curl -I http://guacamole-service:8080/guacamole/
```

Test PostgreSQL connectivity:

```bash
nc -vz postgres-service.db.svc.cluster.local 5432
```

---

# Week 7 - Setup

For resource optimization, CPU and memory requests/limits were configured for the Guacamole and guacd deployments.

Configured resources:

Guacamole:

- CPU Request: 100m
- CPU Limit: 500m
- Memory Request: 256Mi
- Memory Limit: 512Mi

guacd:

- CPU Request: 100m
- CPU Limit: 300m
- Memory Request: 128Mi
- Memory Limit: 256Mi

---

# Week 8 - Debian Backend Setup

## Objective

The Debian backend was added to fulfill the project requirement of providing complete Linux desktops through Guacamole.

The backend container is based on Debian 13 and includes:

- XFCE Desktop environment 
- xrdp remote desktop service
- RDP access on port 3389

## Docker Image

The Dockerfile is located in:

```text
backend/debian/Dockerfile
```

Build the image:

```bash
docker build -t debian-xfce-xrdp:latest backend/debian/
```

Load the image into the local kind cluster:

```bash
kind load docker-image debian-xfce-xrdp:latest --name group7-cluster
```

## Kubernetes Resources

The Kubernetes manifessts are located in:

```text
k8s/backend/debian/
``` 

Required files:
- debian-deployment.yaml
- debian-service.yaml

## Access Credentials

The Debian desktop container contains a test user:

```text
Username: desktopuser
Password: desktoppass
```

These credentials are used for RDP access through Guacamole.

---
