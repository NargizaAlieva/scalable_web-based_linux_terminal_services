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

# Week 3
