# Week 1 - Cluster Foundation

## Umgebung
- Debian 13
- Docker Engine
- kubectl
- kind

## Cluster
Multi-Node kind cluster with:
- 1 control-plane
- 2 workers

## Nachweise

## Nodes
```bash
kubectl get nodes
```

### System Pods
```bash
kubectl get pods -A
```

### Namespaces
```bash
kubectl get namespaces
```

### Angelgete Namespaces
- ingress
- backend
- auth 
- db
