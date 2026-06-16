# Deployment Instruction (Week 1)

## Overview

This document describes how to deploy resources into the Kubernetes cluster.

Cluster foundation and deployment standards were implemented and documented by Mounir.

---

## Cluster Startup

Ensure the cluster is running:

---

## Apply Namespace Configuration
```bash
kubectl apply -f k8s/namespaces.yaml
```

---

## Deployment Workflow
1. Create ConfigMap (if needed)
2. Create Secret (if needed)
3. Apply Deployment
4. Apply Service

---

## Example Deployment Command
```bash
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
```

---

## Verify Deployment
```bash
kubectl get pods -n <namespace>
kubectl get services -n <namespace>
```

---

## Naming Conventions
- Deployment: <app>-deployment
- Service: <app>-service

---

## Labels
```yaml
app: <app-name>
tier: <frontend|backend|db>
project: group7
```

---

## Notes
- All services must use Kubernetes DNS
- No direct IP usage
- Use ConfigMaps and Secrets for configuration

---

# Week 2 - Deployment Standards

## Using the Templates

All services must be deployed using the provided templates.

Steps:

1. Copy the base template:
```bash
cp k8s/base/templates/deployment.yaml <your-service>/deployment.yaml
cp k8s/base/templates/service.yaml <your-service>/service.yaml
```

2. Replace placeholders:

- APP_Name
- NAMESPACE
- IMAGE_NAME
- PORT
- TIER

---

## Applying Resources
```bash
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
```

---

## Namespace Usage

- ingress -> ingress controller
- backend -> Guacamole and desktop containers
- auth -> authentication services
- db -> database services

---

## Best Practices

- Always use labels consistently
- Do not hardcode credentials
- Use ConfigMaps and Secrets
- Define resource limits for all containers

---

# Week 3 - Deployment

## Objective

The goal of Week 3 deployment was to deploy test services in order to verify internal DNS and service-to-service communication.

---

## Test Deployments

### Backend Test Service
File:
k8s/base/examples/test-backend.yaml

Command:
```bash
kubectl apply -f k8s/base/examples/test-backend.yaml
```

Description:

- nginx-based test deployment
- deployed in namespace backend
- exposed via Service test-backend-service

---

### Auth Test Service
File:
k8s/base/examples/test-auth.yaml

Command:
```bash
kubectl apply -f k8s/base/examples/test-auth.yaml
```

Description:

- nginx-based test deployment
- deployed in namespace auth
- exposed via Service test-auth-service

---

## Verification

After deployment, the resources were verified using:

```bash
kubectl get pods -n backend
kubectl get pods -n auth
kubectl get svc -n backend
kubectl get svc -n auth
kubectl get deployments -A
```

---

## Result

- Deployment created successfully
- Pods are running in both namespaces
- Service are accessible inside the cluster

The cluster is ready for testing internal DNS and service communication.

## Deployment Issues and Fixes

During the deployment process, a ConfigMap issue was identified. 

Problem:
- The value "POSTGRES_PORT" was initially defined as a number.
- Kubernetes ConfigMap requires all values in the "data" field to be strings.

Solution:
- Converted the value to a string: "5432"

Result:
- The ConfigMap was successfully applied.
- PostgreSQL deployment could proceed without errors.

The desktop backend initially failed with "ImagePullBackOff" because the image "desktop:latest" was not available inside the kind cluster.

Resolution:
- built the image locally
- loaded the image into the kind cluster
- restarted the deployment

Result: 
- the desktop backend pod is now running successfully

---

# Week 4 - Deployment & Scaling

## Scaling a Deployment
To scale a deployment, use:

```bash
kubectl scale deployment <deployment-name> --replicas=<number> -n <namespace>
```

---

## Example
Scale to 3 replicas:

```bash
kubectl scale deployment scaling-test-deployment --replicas=3 -n backend
```

Scale down to 1 replica:
```bash
kubectl scale deployment scaling-test-deployment --replicas=1 -n backend
``` 

---

## Verify Scaling

```bash
kubectl get pods -n backend
```

Expected:

* Number of pods matches replicas

---

## Best Practises

* Stateless services -> scalable
* Database -> handled separately
* Minimum replicas for critical services: 2

---

## Pod Restart Behavior
Kubernetes automatically restarts pods when they fail or are deleted.

This ensures high availability and system stability.

---

# Week 5 - Service Integration & Deployment Validation

## Objective
Validate that all deployed services communicate correctly within the Kubernetes cluster.

---

## Verified Services

The following services were validated during integration testing:

| Namespace | Service |
| :--- | :--- |
| backend | guacamole |
| backend | guacd |
| backend | desktop-service |
| auth | test-auth-service |
| db | postgres-service |
| ingress | hello-app-service |

---

## Service Discovery

Services communicate through Kubernetes DNS.

### Internal DNS Format

```
<service-name>.<namespace>.svc.cluster.local
```

Examples:

```
guacamole.backend.svc.cluster.local
postgres-service.db.svc.cluster.local
test-auth-service.auth.svc.cluster.local
```

---

## Endpoint Validation

Service endpoints were verified using:

```bash 
kubectl get endpoints -A
```

All critical services successfully resolved to active pod endpoints.

---

## Label and Selector Validation

Service selectors and pod labels were validated to ensure proper routing.

Example:

```yaml
selector:
    app: guacamole
```

Matching pod label:

```yaml
labels:
    app: guacamole
```

---

## Integration Validation

The following communication paths were successfully validated:

* backend -> auth
* backend -> db
* frontend -> guacamole
* guacamole -> guacd

---

## Best Practices

* Use Kubernetes Services instead of pod IPs
* Use DNS-based service discovery
* Keep labels and selectors consistend
* Validate endpoints after deployments

---

## Full Redeployment Validation

A complete redeployment test was performed after removing all project deployments, services, ConfigMaps and Secrets from the cluster namespaces.

The entire Kubernetes platform was redeployed from the GitLab repository structure using recursive `kubectl apply` commands.

Deployment order:

1. Database services
2. Authentication services
3. Backend services
4. Ingress services

The validated that the cluster configuration is reproducible and deployable from version-controlled Kubernetes manifests.

---

# Week 6 - High Availability Deployment

## Objective

The objective of Week 6 was to simulate a worker node failure in the Kubernetes cluster and validate that the deployed services continue running through Kubernetes high availability and pod rescheduling mechanisms.

---

## Cluster Overview 

The Kubernetes cluster consists of:

- 1 Control Plane Node
- 2 Worker Nodes

Nodes:

- group7-cluster-control-plane
- group7-cluster-worker
- group7-cluster-worker2

---

## Deployed Components

The following components were deployed during the HA validation:

| Namespace | Component |

|---|---|

| auth | Keycloak |

| backend | Guacamole |

| backend | guacd |

| backend | Desktop Backend |

| db | PostgreSQL |

| ingress | Hello App |

---

## Node Failure Simulation

To simulate a node failure scenario, the worker node `group7-cluster-worker` was cordoned and drained.

The following commands were executed:

```bash
kubectl cordon group7-cluter-worker

kubectl drain group7-cluster-worker \

  --ignore-daemonsets \

  --delete-emptydir-data
```

## Kubernetes Rescheduling Behavior

After draining the worker node:

- Running pods were evicted automatically
- Kubernetes recreated the affected pods on group7-cluster-worker2
- Services remained reachable after rescheduling
- Internal networking and service discovery continued functioning correctly

Example migrated components:

- PostgreSQL
- Guacamole
- guacd
- Hello App

---

## High Availability Result

The HA simulation was successful.

Observed behavior:

- Pods were automatically rescheduled
- Cluster remained operational 
- Internal communication continued working
- Backend services remained accessible

Known limitation:

- Keycloak experienced intermittent CrashLoopBackOff issues during testing and was excluded from the final HA validation result.

---

## Node Recovery

After testing, the drained worker node was restored:

```bash
kubectl uncordon group7-cluster-worker
```

The node returned to normal scheduling state successfully.

---

# Week 7 - Deployment

Updated the Kubernetes deployment manifests:

- k8s/backend/guacamole/guacamole-deployment.yaml
- k8s/backend/guacamole/guacd-deplyoment.yaml

Added CPU and memory requests/limits to improve scheduling and prevent uncontrolled resource consumption.

The update manifests were applied using:

```bash
kubectl apply -f k8s/backend/guacamole/guacamole-deplyoment.yaml
kubectl apply -f k8s/backend/guacamole/guacd-deployment.yaml
```

---

# Week 8 - Debian Backend Deployment

## Objective

Deploy the Debian 13 XFCE xrdp backend as the terminal server layer of the project.

This component represents the real desktop backend required by the project specification.

## Architecture Position

The Debian backend is part of the backend layer:

```text
Browser -> nginx Ingress -> Guacamole -> guacd -> Debian 13 XFCE xrdp
```

## Deployment Files

```text
backend/debian/Dockerfile
k8s/backend/debian/debian-deployment.yaml
k8s/backend/debian/debian-service.yaml
```

## Deployment Command

Apply the Kubernetes manifests:

```bash
kubectl apply -f k8s/backend/debian/
```

## Kubernetes Deplyoment

The deployment creates a Debian desktop pod using the image:

```text
debian-xfce-xrdp:latest
```

The container exposes:

```text
3389/TCP
```

## Kubernetes Service

The service exposes the Debian backend internally:

```text
debian-service
```

Service type:

```text
ClusterIP
```

Port:

```text
3389/TCP
``` 

## Guacamole Connection Settings

Guacamole can connect to the Debian desktop backend using RDP:

```text
Protocol: RDP
Hostname: debian-service
Port: 3389
Username: desptopuser
Password: desktoppass
```

## Result

The Debian backend is deployed as a seperate Kubernetes service and provides the required Linux desktop backend for Guacamole.

---


 
