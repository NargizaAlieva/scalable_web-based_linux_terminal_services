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

