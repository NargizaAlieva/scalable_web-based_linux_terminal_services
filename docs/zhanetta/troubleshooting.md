# Desktop Backend — Troubleshooting Guide

This guide covers the failure modes observed while developing and operating the
desktop backend layer, with the commands to diagnose and fix each one.

---

## Pods stuck in `Pending`

**Symptom:**

```bash
kubectl get pods -n backend -l app=desktop
# STATUS: Pending
```

**Most common cause:** `desktop-home-pvc` is not bound because the NFS
provisioner or the `nfs` StorageClass is missing. The Deployment mounts
`/home` from this PVC, so pods cannot be scheduled without it.

**Diagnose:**

```bash
kubectl get pvc desktop-home-pvc -n backend        # must be Bound
kubectl get pods -n backend -l app=nfs-provisioner # must be Running
kubectl get storageclass nfs                       # must exist
kubectl describe pod <pod-name> -n backend         # see scheduling events
```

**Fix:** apply the storage manifests first, then re-apply the Deployment:

```bash
kubectl apply -f k8s/backend/desktop/nfs-server.yaml
kubectl apply -f k8s/backend/desktop/user-home-pvc.yaml
```

---

## `ErrImagePull` / `ImagePullBackOff`

**Cause:** the image `desktop:1.0` is built locally and is not in any
registry — it must be loaded into the kind cluster after every rebuild.

**Fix:**

```bash
docker build -t desktop:1.0 backend/desktop/
kind load docker-image desktop:1.0 --name group7-cluster
kubectl rollout restart deployment desktop-deployment -n backend
```

---

## Probe failures / unnecessary restarts under load

**Symptom:** pods restart with events like
`Liveness probe failed: command timed out: "pgrep -x xrdp-sesman" timed out after 1s`
even though xrdp works fine.

**Cause:** under heavy node CPU contention (e.g. right after the HPA scales
several deployments at once), even `pgrep` can take longer than the default
1-second probe timeout to fork/exec.

**Fix:** already configured in `deployment.yaml` — both probes use
`timeoutSeconds: 5` and the liveness probe uses `failureThreshold: 5`. If
restarts still occur, check node pressure:

```bash
kubectl top nodes
kubectl describe pod <pod-name> -n backend | grep -A5 Events
```

---

## HPA shows `TARGETS: <unknown>`

**Cause:** the Metrics Server is not installed; a stock kind cluster does not
ship one, so the HPA has no CPU metrics and will never scale.

**Fix:** install the Metrics Server with the kind-specific TLS flag (see
`deployment.md`, Step 6):

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch deployment metrics-server -n kube-system --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

---

## RDP connects but the screen stays black / session exits immediately

**Checklist:**

1. The user's `~/.xsession` must exist and contain `startxfce4` (created from
   `/etc/skel/.xsession` for provisioned users).
2. `dbus-x11` must be present in the image — XFCE needs a per-session D-Bus
   instance, which `startxfce4` launches automatically.
3. Check the session log for the affected user inside the pod:

```bash
kubectl exec -n backend <pod-name> -- cat /home/<user>/.xsession-errors
kubectl logs -n backend <pod-name>  
```

---

## xrdp-sesman does not start after a container restart

**Cause:** stale PID files (`xrdp.pid`, `xrdp-sesman.pid`) left over from the
previous run block the daemons from starting.

**Fix:** already handled — `entrypoint.sh` removes PID files under both
`/var/run/xrdp` and `/run/xrdp` on every start, then waits until sesman is
running and has created its control socket (`/run/xrdp/sockdir/sesman.socket`;
xrdp 0.10 uses a unix socket instead of the legacy TCP port 3350) before
starting xrdp. If startup still fails, the entrypoint exits with an error
after 30 seconds so Kubernetes restarts the pod; the reason is visible via:

```bash
kubectl logs -n backend <pod-name> --previous
```

---

## New Keycloak user cannot log in to the desktop

**Cause:** the Linux account inside the desktop pods is created by the
`user-sync` component (30-second loop), not at login time. PAM's `auth` phase
runs before the `session` phase, so the `create-user.sh` fallback cannot
create the account in time for a first login (see `setup.md`).

**Diagnose:**

```bash
kubectl logs -n backend deploy/user-sync-deployment --tail=50
kubectl exec -n backend <desktop-pod> -- id <username>
```

**Fix:** wait for the next sync cycle (max 30 s) or check that user-sync can
reach Keycloak and the desktop pods.

---

## Connection to `desktop-service:3389` refused from a test pod

**Cause:** the NetworkPolicy `desktop-netpol` only allows ingress on 3389 from
pods labelled `app: guacd` or `app: desktop`. An unlabelled busybox test pod
is blocked by design.

**Fix:** run the connectivity check from a desktop pod (allowed by the
policy):

```bash
kubectl exec -n backend deploy/desktop-deployment -- \
  bash -c 'exec 3<>/dev/tcp/desktop-service/3389 && echo open'
```

Note: NetworkPolicies are only enforced if the CNI supports them. Recent kind
versions enforce them out of the box; on older kind clusters without policy
support the traffic is simply not restricted.

---

## Cluster DNS broken after a Docker Desktop / host restart

**Symptom:** pods run fine and services work by ClusterIP, but name lookups
fail — e.g. `test-desktop.sh` reports
`desktop-service:3389 not reachable via cluster DNS` while
`xrdp listening on 3389 inside pod` passes, and `getent hosts desktop-service`
returns nothing inside pods.

**Cause:** after the Docker/WSL VM restarts, kind nodes can keep stale
DNS/conntrack state pointing at the old CoreDNS pod IPs.

**Fix:** restart the cluster DNS and kube-proxy, then re-run the test:

```bash
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout restart daemonset kube-proxy -n kube-system
bash tests/desktop/test-desktop.sh
```

---

## Quick validation

The full automated check for this layer:

```bash
bash tests/desktop/test-desktop.sh
```

It validates the namespace, Deployment, pod readiness, Service endpoints,
in-pod and cluster-DNS RDP reachability, PVC binding and write access,
persistence across a pod restart, HPA and PDB configuration, and the
NetworkPolicy.