# Testing Results

## Overview

This document contains the validation steps for the desktop backend container and its deployment within the Kubernetes cluster.

The goal is to verify that the Docker image builds successfully and that the desktop backend runs correctly inside the cluster.

---

## Docker Image Build Test

Command:
```bash
docker build -t desktop:latest backend/desktop/
```

Result:

* Docker image built successfully
* Debian 13 base system included
* XFCE and xrdp installed correctly

---

## Deployment Test

Command:
```bash
kubectl apply -f k8s/backend/desktop/deployment.yaml
kubectl get pods -n backend
``` 

Result:

* desktop pod created successfully
* pod status: Running
* no restart loops observed

---

## Service Test

Command:
```bash
kubectl apply -f k8s/backend/desktop/service.yaml
kubectl get services -n backend
```

Result:

* desktop-service created successfully
* type: ClusterIP
* port 3389 exposed for internal access

---

## Verification Results

The testing confirms that:

* the Docker image builds correctly
* the desktop backend container runs inside Kubernetes
* the pod is stable and does not restart
* the service is accessible within the cluster
* Kubernetes networking and DNS are functioning correctly

---

## Summary (Week 1-2)

The desktop backend image has been successfully built, and the desktop service has been deployed within the Kubernetes cluster.

Core functionality, including container deployment and internal service exposure, has been validated successfully.

The desktop backend is prepared for further integration with the Guacamole layer in the next project stage.

---

## Week 3 - Local RDP Connectivity Test 

Command:
```bash
docker run -d --name desktop-test -p 3389:3389 desktop:latest
```

Result:

* desktop container started successfully
* port 3389 exposed and accessible from host
* container remained stable during runtime

---

## XFCE Desktop Session Test

Connection:

localhost:3389

Credentials:
```bash
username: desktopuser
password: desktoppass
```
Note: local testing used hardcoded credentials. 
In Kubernetes, password is injected from desktop-secret at runtime.

Result:

* RDP connection was successfully established
* XFCE desktop environment loaded correctly
* graphical user interface was fully functional
* user session started without errors

---

## Restart and Reconnection Test

Command:
```bash
docker restart desktop-test
```

Result:

* container restarted successfully
* xrdp service became available again after restart
* reconnection to localhost:3389 was successful
* XFCE desktop loaded correctly after reconnecting

---

## Observations

* initial connection required a few seconds to establish
* no crashes or session failures observed
* container behaved as a stable desktop environment
* issue with xrdp-sesman after restart was resolved by cleaning PID files in Dockerfile

---

## Summary

The desktop backend container was successfully validated locally.

The system supports:

* RDP connectivity
* XFCE graphical desktop environment
* stable user sessions
* successful reconnection after container restart

This confirms that the desktop backend layer is fully functional and ready for integration with the Guacamole layer.

---
## Week 4 - Guacamole Integration Test

## Desktop Service Connectivity Test (Kubernetes)

Command:

```bash
kubectl run rdp-test --image=busybox -n backend -it --rm -- sh
``` 
Inside the container:
```bash
nc -zv desktop-service 3389
``` 
Result:

- TCP connection to desktop-service:3389 was successful
- RDP port is reachable within the cluster
- Internal Kubernetes networking is functioning correctly
- The desktop backend was successfully integrated with the Guacamole layer.

The desktop backend was successfully integrated with the Guacamole layer.

Connection flow:

Browser → Ingress → Guacamole → guacd → desktop-service → Desktop container

The Guacamole layer established an RDP connection to the desktop backend using the internal Kubernetes service `desktop-service` on port `3389`.

Result:

- Desktop pod is running in the `backend` namespace.
- `desktop-service` correctly resolves to the desktop pod endpoint.
- TCP port `3389` is reachable within the cluster.
- The XFCE desktop environment is accessible through the browser.
- End-to-end system integration is confirmed.

---

## Week 5 - Backend Scaling Validation 

### Scaling to 3 Replicas

Command:

```bash
kubectl scale deployment desktop-deployment --replicas=3 -n backend
```

Verification:

```bash
kubectl get pods -n backend -l app=desktop
kubectl get endpoints desktop-service -n backend
```

Result:

- desktop backend scaled successfully from 1 to 3 replicas
- all desktop pods entered Running state
- desktop-service remained accessible during scaling
- Kubernetes service resolved multiple backend endpoints correctly
- internal RDP communication on port 3389 remained functional

---

## Guacamole Accessibility Validation

The desktop backend was successfully accessed through Apache Guacamole using a browser-based connection.

Validation results:

- Guacamole connection established successfully
- XFCE desktop environment loaded correctly
- browser-based desktop session was fully functional
- desktop connection remained stable during runtime
- integration between Guacamole and the desktop backend operated correctly

---

### Scaling to 5 Replicas

Command:

```bash
kubectl scale deployment desktop-deployment --replicas=5 -n backend
```

Verification:

```bash
kubectl get pods -n backend -l app=desktop
kubectl get endpoints desktop-service -n backend
```

Result:

- desktop backend scaled successfully to 5 replicas
- all desktop pods entered Running state
- no restart loops or crash behavior were observed
- desktop-service remained stable during scaling
- Kubernetes service updated backend endpoints automatically
- internal RDP communication remained functional during runtime

Observations:

- pod startup behavior remained stable during scaling
- Kubernetes handled replica creation automatically
- backend runtime behavior remained responsive and consistent

---

## Pod Recovery Validation

### Pod Deletion Test

Command:

```bash
kubectl delete pod desktop-deployment-58785b9db9-frwhs -n backend
```

Verification:

```bash
kubectl get pods -n backend -l app=desktop
```

Result:

- Kubernetes automatically recreated the deleted pod
- deployment maintained the desired replica count
- all desktop backend pods returned to Running state
- backend service remained available after recovery
- desktop accessibility through Guacamole remained functional

Additional Validation:

- desktop backend remained accessible through Guacamole after pod recovery
- browser-based desktop session reconnected successfully
- XFCE desktop environment loaded correctly after recovery
- session stability was preserved during Kubernetes recovery operations

Observations:

- Kubernetes recovery behavior operated correctly
- pod recreation occurred automatically without manual intervention
- backend runtime stability remained consistent after pod recovery

---

## Week 6 - Resource Management & Performance Observation

### Resource Configuration Validation

The desktop backend deployment was reviewed for CPU and memory configuration.

Current resource configuration:

```yaml
requests:
  cpu: "500m"
  memory: "512Mi"
limits:
  cpu: "1000m"
  memory: "1Gi"
```

Verification command:

```bash
kubectl describe deployment desktop-deployment -n backend
```

Result:

- CPU and memory requests were successfully configured for the desktop backend container
- resource limits were correctly applied within the Kubernetes deployment
- desktop backend pods remained in Running state with the configured resource values
- Kubernetes deployment remained stable during validation

---

### Resource Usage Observation

Command:

```bash
kubectl top pods -n backend
```

Result:

- resource usage command was tested
- Metrics Server was not available in the local cluster
- runtime behavior was evaluated through pod status, restart count, scaling behavior, and service responsiveness
- no abnormal pod behavior was observed during validation

---

### Runtime Stability Under Resource Limits

The desktop backend runtime behavior was observed after scaling and resource validation.

Result:

- desktop backend remained stable under configured resource limits
- all desktop backend pods continued running correctly after scaling operations
- no CrashLoopBackOff behavior was observed
- no unexpected restart loops occurred
- Guacamole desktop access remained responsive during runtime observation

---

## Week 7 - High Availability, Recovery & Failure Scenario Validation

### Pod Deletion Test — HA Validation (3-node cluster)

Command:
```bash
kubectl delete pod desktop-deployment-5f4d4d4c64-4rf6q -n backend
kubectl get pods -n backend -l app=desktop
```

Result:

- deleted pod was automatically recreated by Kubernetes
- deployment maintained the desired replica count of 3
- new pod entered Running state with 0 restarts
- remaining pods were not affected during recreation

---

### Deployment Restart Test

Command:
```bash
kubectl rollout restart deployment desktop-deployment -n backend
kubectl get pods -n backend -l app=desktop
```

Result:

- all pods were recreated with new ReplicaSet
- 3 pods returned to Running state with 0 restarts
- desktop-service continued routing traffic during rollout
- no service interruption was observed

---

### Replica Count Validation After Recovery

Command:
```bash
kubectl get deployment desktop-deployment -n backend
```

Result:

- READY: 3/3
- AVAILABLE: 3
- desired replica count maintained after all failure scenarios
- Kubernetes self-healing operated correctly without manual intervention

---

### RDP Connectivity After Recovery

Command:
```bash
kubectl run rdp-test --image=busybox -n backend -it --rm -- sh
```

Inside the container:
```bash
nc -zv desktop-service 3389
```

Result:

- desktop-service (10.96.200.130:3389) open
- TCP port 3389 remained reachable after pod recovery
- desktop-service correctly resolved to available pod endpoints
- RDP connectivity was restored automatically after pod recreation