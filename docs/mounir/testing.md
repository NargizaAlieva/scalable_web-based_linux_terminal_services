# Testing Results (Week 1)

## Overview 

This document contains the validation tests for the Kubernetes cluster setup.

---

## 1. Node Verification

Command:
```bash
kubectl get nodes
```

Result:
- 1 control-plane node
- 2 worker nodes
- all nodes in "Ready" state

---

## 2. System Pods Check

Command:
```bash
kubectl get pods -A
```

Result:
- All system pods running
- No crash loops observed

---

## 3. Namespace Verification

Command:
```bash
kubectl get namespaces
``` 

Expected namespaces:
- ingress
- backend
- auth
- db

---

## 4. Pod Scheduling Test

Command: 
```bash
kubectl run test-nginx --image=nginx --restart=Never -n backend
```

Verification:
```bash
kubectl get pods -n backend
```

Result:
- Pod successfully scheduled
- Status: Running

Cleanup:
```bash
kubectl delete pod test-nginx -n backend
```

--- 

## 5. Observations

- Cluster successfully schedules pods
- Networking functional within cluster
- Kubernetes control plane stable

---

## Conclusion 

The Kubernetes cluster is fully operational and ready for further development and deployment in Week 2.

---

# Week 2 - Testing Results

## ConfigMap Test
```bash
kubectl apply -f k8s/base/examples/configmap.yaml
kubectl get configmap -n backend
```

Result:

- ConfigMap successfully created

Output Example in Terminal:
```
debian@debian:~/20261_group_07$ kubectl get configmap -n backend
NAME               DATA   AGE
example-config     2      57s
kube-root-ca.crt   1      5d15h
```

---

## Secret Test
```bash
kubectl apply -f k8s/base/examples/secret.yaml
kubectl get secret -n backend
```

Result:

- Secret successully created

Output Example in Terminal:
```
debian@debian:~/20261_group_07$ kubectl get secret -n backend
NAME             TYPE     DATA   AGE
example-secret   Opaque   2      60s
```

---

## Deployment Test
```bash
kubectl apply -f k8s/base/examples/example-deployment.yaml
kubectl get pods -n backend
``` 

Result:

- Pod created and running

Output Example in Terminal:
```
debian@debian:~/20261_group_07$ kubectl get pods -n backend
NAME                                     READY   STATUS    RESTARTS   AGE
demo-nginx-deployment-84cd594c58-k97ht   1/1     Running   0          62s
```

---

## Service Test
```bash
kubectl apply -f k8s/base/examples/example-service.yaml
kubectl get svc -n backend
```

Result:

- Service created successfully
- ClusterIP assigned

Output Example in Terminal:
```
debian@debian:~/20261_group_07$ kubectl get svc -n backend
NAME                 TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)   AGE
demo-nginx-service   ClusterIP   10.96.161.157   <none>        80/TCP    11s
```

---

## Conclusion

The Kubernetes base templates, configuration objects, and deployment standards are working correctly.

The system is ready for team integration in Week 3.

---

# Week 3 - Testing Results

## Objective

The goal of Week 3 testing was to verify:
- internal Kubernetes DNS resolution
- service-to-service communication
- cross-namespace communication

---

## 1. Same Namespace DNS Test

Command:
```bash
kubectl run dns-debug -n backend --image=busybox:1.36 -it --rm -- sh
```

Inside the pod:
```bash
nslookup test-backend-service
wget -qO- http://test-backend-service
```

Result:

- DNS resolved successfully
- Service returned nginx welcom page
- Internal communication within namespace works

---

## 2. Cross Namespace Test (auth -> backend)

Command:
```bash
kubectl run dns-debug -n auth --image=busybox:1.36 -it --rm -- sh
```

Inside the pod:
```bash
nslookup test-backend-service.backend.svc.cluster.local
wget -qO- http://test-backend-service.backend.svc.cluster.local
```

Result:

- DNS resolution successfully across namespaces
- HTTP request returned nginx welcom page
- Service reachable from another namespace

---

## 3. Reverse Cross Namespace (backend -> auth)

Command:
```bash
kubectl run dns-debug -n backend --image=busybox:1.36 -it --rm -- sh
```

Inside the pod:
```bash
nslookup test-auth-service.auth.svc.cluster.local
wget -qO- http://test-auth-service.auth.svc.cluster.local
```

Result:

- DNS resolution successfully
- Communication works in both directions
- Services accessible across namespaces

---

## Observations

- Kubernetes DNS automatically resolves service names
- Full service DNS format:
    ..service.cluster.local
- NXDOMAIN messages appeared during lookup attempts but did not affect final resolution

---

## Conclusion

- Internal DNS communication is working correctly
- Service-to-service communication is functional
- Cross-namespace communication is verified

The Kubernetes cluster is ready for integration and scaling in Week 4.

---

## 4. Backend and Database Service Validation

The following backend  services were validated via internal DNS:

- guacamole
- guacd
- postgres-service.db.svc.cluster.local

Command used:

```bash
kubectl run dns-debug -n backend --image=busybox:1.36 -it --rm -- sh
nslookup guacamole
nslookup guacd
nslookup postgres-service.db.svc.cluster.local
```

Result:

- All services were resolved successfully by Kubernetes DNS
- Backend and database communication paths are prepared for integration

Additionl services were tested from a debug pod in the "backend" namespace.

### Guacamole Service Test

Command:
```bash
wget -qO- http://guacamole:8080
```

Result:

- The service responded with HTTP 404
- This confirms that the Guacamole service is reachable
- The response indicates application-level connectivity, even though the root path was not available

---

### PostgreSQL DNS Test

Command:
```bash
nslookup postgres-service.db.svc.cluster.local
```

Result:
- DNS resolution successful
- PostgreSQL service is reachable through Kubernetes internal DNS

---

### Conclusion

The backend and database services are correctly registered in the cluster.
Internal communication between components is working and ready for further integration.

---

# Week 4 - Testing Results

## Pod Restart Test

Command:

```bash
kubectl delete pod <pod-name> -n backend
```

Result:
* Pod was automatically recreated
* Number of replicas remained constant

Conclusion:
* Kubernetes self-healing works correctly

---

## Scaling Test

### Scale Up
```bash
kubectl scale deployment scaling-test-deployment --replicas=3 -n backend
```

Result:
* 3 pods running

---

### Scale Down
```bash
kubectl scale deployment scaling-test-deployment --replicas=1 -n backend
```

Result:
* 1 pod running

---

## Service Stability Test

Command:
```bash
kubectl run rest-client --image=busybox:1.36 -it --rm --restart=Never -n backend -- sh
```

Inside container:
```bash
wget -qO- http://scaling-test-service
```

Result:
* Service reachable during scaling

---

## Conclusion

* Pod restart (self-healing) works
* Scaling works correctly
* Services remain stable during scaling

The cluster is stable and ready for further integration.

---

# Week 5 - Integration & Networking Testing

## Objective

Validate internal service communication and troubleshoot Kubernetes networking issues.

---

## DNS Resolution Test

### Guacamole Service

```bash
nslookup guacamole
```

Result: 
```
guacamole.backend.svc.cluster.local
```

DNS resolution successful.

---

### PostgreSQL Service

```bash
nslookup postgres-service.db.svc.cluster.local
```

Result:
```
postgres-services.db.svc.cluster.local
```

Cross-namespace DNS resolution successful.

---

### Authentication Service

```bash
nslookup test-auth-service.auth.svc.cluster.local
```

Result:
```
test-auth-service.auth.svc.cluster.local
```

Authentication service reachable.

---

## HTTP Connectivity Test

### Guacamole Frontend

```bash
curl -I http://guacamole:8080/guacamole/
```

Result:
```
HTTP/1.1 200
```

The Guacamole frontend responded successfully.

---

### Authentication Service
```bash
curl -I http://test-auth-service.auth.svc.cluster.local
```

Result:
```
HTTP/1.1 200 OK
```

Authentication service reachable through Kubernetes DNS.

---

## TCP Connectivity Test

### PostgreSQL Database

```bash
nc -vz postgres-service.db.svc.cluster.local 5432
```

Result:
```
open
```

PostgreSQL TCP port reachable.

---

## Endpoint Validation

```bash
kubectl get endpoints -A
```

Result:
* All major services contained active endpoints
* No missing endpoint mappings detected

---

## Log Validation

The following logs were reviewed:
```bash
kubectl logs deployment/guacamole -n backend
kubectl logs deployment/guacd -n backend
kubectl logs deployment/postgres-deployment -n db
kubectl logs deployment/test-auth -n auth
```

Result:

* No critical runtime errors detected
* Services started successfully

---

## Conclusion

The Week 5 integration tests confirmed:

* Kubernetes DNS works correctly
* Cross-namespace communication works
* Services communicate successfully 
* HTTP and TCP connectivity function correctly
* Core backend services are operational

The cluster integration is stable and ready for high-availability validation in Week 6.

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

- PostgreSQL connectivity
- Kubernetes DNS resolution
- Cross-namespace communication
- Service endpoint creation
- Internal HTTP communication
- Keycloak deployment startup
- Kubernetes ingress deployment

---

### PostgreSQL Connectivity Validation

Database connectivity from the auth namespace was validated using a temporary PostgreSQL client container.

Connection to:
```
postgres-service.db.svc.cluster.local
```

was successful.

---

## Keycloak Validation

The Keycloak deployment initially required extended startup time after the clean redeployment.

After increasing the resource allocation and allowing sufficient initialization time, the Keycloak service started successfully and became reachable through browser-based access using Kubernetes port forwarding.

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

### Missing Realm Configuration

After the clean redeployment, the expected Keycloak realm:

```
group7
```

was not available

No Keycloak realm import/export configuration file was found inside the repository structure.

This indicates that the Keycloak authentication configuration is currently only partially reproducible from GitLab manifests.

---

## Conclusion 

The clean redeployment test confirmed that:

- Kubernetes networking functions correctly 
- Service discovery works correctly
- Cross-namespace communication works correctly 
- PostgreSQL integration works correctly
- Keycloak deployment can start successfully

The validation also identified missing authentication configuration dependencies that should be added to the repository for fully reproducible platform deployment.

---

# Week 6

## Objective

The purpose of this test was to validate Kubernetes high availability behavior after simulating a worker node failure.

---

## Test 1

Pod Rescheduling -> passed

## Test 2

Guacamole accessable -> passed

## Test 3

PostgreSQL accessable -> passed

## Known Problems

During testing, the Keycloak deployment occasionally entered CrashLoopBackOff.

Observed issue:

- Java runtime crashes
- Exit code 134
- Intermittent startup instability

Impact:

- Keycloak authentication was unstable during HA testing
- Other backend services continued functioning normally

---

# Week 7 - Testing

Validation steps:

1. Applied updated deplyoment manifests.
2. Verified successful rollout of deployments.
3. Checked deployment resource configuration using:

```bash
    kubectl describe deplyoment guacamole-deployment -n backend
    kubectl describe deplyoment guacd-deployment -n backend
```

4. Confirmed all backend pods were running successfully:

```bash 
kubectl get pods -n backend
```

Result:

- Guacamole deployment running successfully
- guacd deplyoment running successfully 
- Resource requests and limits correctly applied
- No service interruption observed after deployment

---

# Week 8 - Debian Backend Testing

## Objective

Validate that the Debian 13 XFCE xrdp backend is running and reachable inside the Kubernetes cluster.

## Pod Verification

```bash
kubectl get pods -n backend
```

Result:

```text
debian-deplyoment-... 1/1 Running
```

The Debian backend pod started successfully.

## Service Verification

Command:

```bash
kubectl get svc -n backend
``` 

Result:
```text
debian-service ClusterIP 3389/TCP
```

The Debian backend service was created successfully.

## RDP Port Connectivity Test

A temporary test pod was started:

```bash

```

Inside the test pod, the RDP port was tested:

```bash
nc -vz debian-service 3389
``` 

Result:

```text
debian-service (10.96.167.139:3389) open
``` 

## Validation Result

The test confirms that:

* the Debian backend pod is running
* the Kubernetes service exists
* xrdp is reachable through the internal service
* the backend can be used by Guacamole via RDP

## Conclusion 

The Debian 13 XFCE xrdp backend was successfully added and validated.

This fulfills the requirement for complete Linux desktop provisioning through Guacamole.

---

