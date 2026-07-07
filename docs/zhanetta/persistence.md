# Persistent Home Directory Storage

## Overview

This document describes how user home directories are persisted in the desktop
backend layer, the validation performed, and the known limitations.

The objective is twofold:

1. data under `/home` must **survive desktop pod restarts and recreation**, and
2. because the cluster is **multi-node** (1 control-plane + 3 workers), the same
   `/home` must be shared by desktop pods running on **different worker nodes**,
   so the desktop layer can scale across nodes without a single point of failure.

---

## Why not plain ReadWriteOnce

The first implementation used a single `ReadWriteOnce` (RWO) PVC mounted at
`/home`. It correctly persisted data across pod restarts, but on a multi-node
cluster it had a serious side effect:

- An RWO volume can be attached to **only one node at a time**. Once the volume
  bound to `worker3`, the scheduler was forced to place **all** desktop replicas
  on `worker3`. Verified in practice: all 3 desktop pods ran on the same node.
- This defeats horizontal HA for the desktop layer — losing that one node takes
  down every desktop at once, and pods cannot spread across nodes.

To allow desktop pods on different nodes to share `/home`, the storage was moved
to **ReadWriteMany (RWX)** backed by an in-cluster NFS server.

---

## Design (current: RWX over NFS)

```
desktop pods (worker, worker2, worker3)
        │  mount /home  (NFS RWX)
        ▼
NFS-Ganesha server  ──(ClusterIP 10.96.100.100)──►  backing PVC (local-path RWO)
```

### Components (`k8s/backend/desktop/`)

| File | Purpose |
|------|---------|
| `nfs-server.yaml` | NFS-Ganesha userspace server (Deployment, Service with fixed ClusterIP, RBAC, backing PVC, `nfs` StorageClass) |
| `user-home-pvc.yaml` | `desktop-home-pvc` — RWX PVC, dynamically provisioned by the `nfs` StorageClass |
| `deployment.yaml` | desktop Deployment; mounts the RWX PVC at `/home`, with pod anti-affinity to spread replicas across nodes |

### Why a userspace NFS server (NFS-Ganesha)

The in-**kernel** NFS server (`knfsd`) does **not** work inside a pod on the
kind/WSL2 kernel: although the kernel NFS *client* loads fine, `knfsd` never
starts its threads inside a pod network namespace (`/proc/fs/nfsd/threads`
stayed `0` and nothing listened on port 2049). The userspace **NFS-Ganesha**
server (`registry.k8s.io/sig-storage/nfs-provisioner`) listens normally in the
pod netns and works reliably. It also dynamically provisions RWX PVs.

### Why a fixed ClusterIP

The NFS mount is performed by the **kubelet in the node's network namespace**,
which cannot resolve cluster DNS (`*.svc.cluster.local`). The NFS server Service
therefore uses a fixed `clusterIP: 10.96.100.100`, and the provisioner writes
that IP (not a DNS name) into every PV it creates. kube-proxy routes the
ClusterIP from the node host to the server pod, so the mount succeeds from any
node.

### Why /home

Dynamically provisioned Linux accounts (created by the `user-sync` component,
with the PAM script `create-user.sh` as fallback) get their home under
`/home/<user>`. Mounting the shared RWX volume at `/home` means every
user's files, desktop config and XFCE session settings live on persistent,
node-independent storage automatically, and are visible from whichever pod the
user's session lands on.

---

## Validation Results

Performed on `group7-cluster` (kind, 4 nodes) with 3 desktop replicas.

### 1. PVC is bound as ReadWriteMany

```bash
kubectl get pvc desktop-home-pvc -n backend
# STATUS Bound, ACCESS MODES RWX, STORAGECLASS nfs
```

### 2. Pods spread across different nodes

```bash
kubectl get pods -n backend -l app=desktop -o wide
```

Result: the 3 desktop pods were scheduled on **three different** nodes
(`worker`, `worker2`, `worker3`) — previously impossible with RWO.

### 3. /home is shared across nodes (core RWX test)

```bash
# write from the pod on 'worker'
kubectl exec -n backend <pod-on-worker>  -- sh -c "echo 'shared across nodes via NFS' > /home/cross-node.txt"
# read from the pod on 'worker3' (different node)
kubectl exec -n backend <pod-on-worker3> -- cat /home/cross-node.txt
```

Result: the file written on one node was read back unchanged from a pod on a
**different** node — the same `/home` is shared cluster-wide.

### 4. Data survives pod restart

```bash
kubectl delete pod -n backend <pod-on-worker3>
# read the same file from the recreated pod
kubectl exec -n backend <new-pod> -- cat /home/cross-node.txt
```

Result: the file survived pod deletion and recreation.

### Automated confirmation

The desktop test suite (`tests/desktop/test-desktop.sh`) also verifies the PVC
is bound, mounted at `/home`, writable, and that a marker survives a pod
restart.

---

## Persistence Behaviour

| Event                          | Effect on /home data |
|--------------------------------|----------------------|
| Container restart (liveness)   | preserved            |
| Pod deletion / recreation      | preserved            |
| Pod rescheduled to another node| preserved (shared NFS)|
| Deployment rollout restart     | preserved            |
| NFS server pod restart         | preserved (data on backing PVC); brief I/O pause |
| Backing PVC deletion           | **data lost**        |

---

## Limitations

### 1. Single NFS server replica (SPOF for storage)

The NFS-Ganesha server runs as a **single** pod. If it is down, `/home` I/O
stalls until it is rescheduled (the data itself is safe on the backing PVC).
The desktop *compute* layer is now HA across nodes, but the storage backend is
not yet replicated.

### 2. Backing volume is still RWO local-path

The NFS server's own backing PVC uses the default `local-path` RWO storage, so
the underlying data physically lives on one node. This is acceptable because a
single server pod consumes it, but it means node loss of that node affects the
backing store until rescheduled.

### 3. NFS performance

Access to `/home` now goes over NFS rather than local disk, which adds latency.
For interactive XFCE sessions this is acceptable, but heavy disk workloads would
be slower than node-local storage.

### 4. Shared single home tree

All replicas share one `/home`. Per-user isolation is by directory
(`/home/<user>`), not by volume.

---

## Recommended Improvements (Production)

- **Replicated / HA storage** — replace the single NFS server with a replicated
  distributed filesystem (CephFS, GlusterFS, Longhorn) to remove the storage
  SPOF while keeping RWX semantics.
- **StatefulSet with `volumeClaimTemplates`** — if per-pod isolated home volumes
  are preferred over a shared tree, each replica would get its own PVC.

---

## Summary

- `/home` is persisted on a **ReadWriteMany** volume served by an in-cluster
  **NFS-Ganesha** server, dynamically provisioned via the `nfs` StorageClass.
- This allows desktop pods to **spread across multiple worker nodes** while
  sharing the same home directories — validated by writing on one node and
  reading on another, and by surviving pod restarts.
- A userspace NFS server is required because the in-kernel `knfsd` does not run
  inside a pod on the kind/WSL2 kernel; a fixed Service ClusterIP is required
  because node-side NFS mounts cannot resolve cluster DNS.
- The main remaining limitation is the single NFS server replica (storage SPOF),
  with replicated storage documented as the production upgrade path.