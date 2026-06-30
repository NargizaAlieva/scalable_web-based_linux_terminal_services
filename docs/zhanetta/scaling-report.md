# Desktop Backend Scaling Report

## Overview

This report documents the horizontal scaling validation of the desktop backend
layer. The assignment requires that at least layers 2 and 4 scale
linearly. This report demonstrates the desktop layer scaling across **1 → 3 → 5**
replicas, with pods distributed over multiple worker nodes.

All results were collected on `group7-cluster` (kind, 1 control-plane + 3 worker
nodes).

---

## What enables linear scaling

Two pieces make the desktop layer scale linearly across nodes:

1. **Stateless desktop pods** — each desktop pod is an independent XFCE/xrdp
   instance. Adding a replica adds capacity for more concurrent users.
2. **ReadWriteMany `/home` storage (NFS)** — because the home volume is RWX
   (see `persistence.md`), a pod is not pinned to the node that holds the
   volume. Replicas can therefore be scheduled on **any** worker node. With the
   previous ReadWriteOnce volume, all replicas were forced onto a single node.

A pod anti-affinity rule (`deployment.yaml`) additionally encourages the
scheduler to spread replicas across nodes.

The `desktop-service` (ClusterIP) load-balances RDP connections across all ready
desktop endpoints, so Guacamole automatically benefits from added replicas.

---

## Scaling commands

```bash
# scale to 1
kubectl scale deployment desktop-deployment -n backend --replicas=1
# scale to 3 (baseline)
kubectl scale deployment desktop-deployment -n backend --replicas=3
# scale to 5
kubectl scale deployment desktop-deployment -n backend --replicas=5

# verify
kubectl get pods -n backend -l app=desktop -o wide
kubectl get endpoints desktop-service -n backend
```

---

## Results

### Replica count

| Target replicas | Pods Running / Ready | Restarts | Result |
|-----------------|----------------------|----------|--------|
| 1               | 1 / 1                | 0        | OK     |
| 3 (baseline)    | 3 / 3                | 0        | OK     |
| 5               | 5 / 5                | 0        | OK     |

The deployment reported `READY 3/3` and `READY 5/5` respectively, with no
restart loops and no `CrashLoopBackOff`.

### Node distribution

At 3 replicas, the pods were placed on **three different** worker nodes:

```
desktop-deployment-...-7csbl   group7-cluster-worker2
desktop-deployment-...-rjz9l   group7-cluster-worker
desktop-deployment-...-sj8g9   group7-cluster-worker3
```

At 5 replicas, the pods were distributed across all three worker nodes (1/2/2):

```
worker  : 1 pod
worker2 : 2 pods
worker3 : 2 pods
```

This confirms the layer scales **across nodes**, not just on a single node — the
key improvement over the earlier ReadWriteOnce setup, where all replicas were
pinned to one node.

### Service endpoints

`desktop-service` tracked the changing pod count automatically — the number of
ready endpoints matched the replica count at each step (3 endpoints at 3
replicas, 5 at 5), so RDP traffic is balanced across all running desktops.

### Scale-down

Scaling back from 5 → 3 settled cleanly to exactly 3 Running pods
(`deployment 3/3 AVAILABLE`), with surplus pods terminated gracefully.

---

## Autoscaling (HPA)

A HorizontalPodAutoscaler (`desktop-hpa`) is configured for automatic scaling. This requires the Metrics Server to be installed in the cluster (see `deployment.md`, Step 6) — without it, CPU metrics show as `<unknown>` and the HPA cannot scale.

```bash
kubectl get hpa desktop-hpa -n backend
```

- `minReplicas: 3`
- `maxReplicas: 5`
- target: 70% average CPU utilization

When average CPU across desktop pods exceeds 70%, the HPA adds replicas (up to
5); when load drops, it scales back down to the baseline of 3.

---

## Recovery during scaling

Self-healing was validated alongside scaling (also covered by
`tests/desktop/test-desktop.sh`):

- deleting a desktop pod → Kubernetes recreated it automatically and the desired
  replica count was restored
- `desktop-service` remained available throughout, routing to the remaining
  ready pods

---

## Summary

- The desktop backend scales linearly across **1 → 3 → 5** replicas, validated
  live with all pods reaching Ready and zero restarts.
- Pods are distributed across **all three worker nodes**, enabled by the RWX NFS
  `/home` storage plus pod anti-affinity.
- `desktop-service` load-balances across replicas, and the HPA (min 3, max 5,
  70% CPU) provides automatic scaling.
- This fulfils the assignment requirement of linear scalability for Layer 4.