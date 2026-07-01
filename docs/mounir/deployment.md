# Cluster Deployment Standards

## Purpose

This document explains the deployment standards used for the shared Kubernetes foundation. It focuses on the parts maintained by Mounir: namespaces, base templates, deployment order, validation commands and the general rules that team services should follow.

For the full clean Debian 13 setup, use `docs/mounir/reproducible-debian13-deployment.md`.

## Deployment Order

Apply resources in dependency order:

1. Create or verify the kind cluster.
2. Apply project namespaces.
3. Install required cluster components such as CloudNativePG, NGINX Ingress and Metrics Server.
4. Build and load local backend images into kind.
5. Create or reconcile Kubernetes Secrets.
6. Apply the production Kustomization.
7. Initialize or reconcile the Guacamole database.
8. Run the validation scripts.

The order matters because some manifests depend on operators, local images or Secrets that must exist before the application pods can start.

## Namespaces

Project namespaces are defined in:

```text
k8s/namespaces.yaml
```

Apply them with:

```bash
kubectl apply -f k8s/namespaces.yaml
kubectl get namespaces ingress backend auth db gitea
```

Namespace usage:

- `ingress` for ingress-related resources
- `backend` for Guacamole, guacd and desktop backend services
- `auth` for authentication services
- `db` for database and backup services
- `gitea` for the local Git, CI/CD and registry platform

## Base Templates

The shared templates are:

```text
k8s/base/templates/deployment.yaml
k8s/base/templates/service.yaml
```

New team services should start from these templates when possible. Replace the placeholder values for:

- `APP_NAME`
- `NAMESPACE`
- `IMAGE_NAME:TAG`
- `CONTAINER_PORT`
- `SERVICE_PORT`
- `TIER`

## Naming and Labels

Use consistent names:

- Deployment: `<app>-deployment`
- Service: `<app>-service`, except established service names such as `guacd`
- ConfigMap: `<app>-config`
- Secret: `<app>-secret`

Use these labels on project resources:

```yaml
app: <app-name>
tier: <frontend|backend|db|auth|ingress|devops>
project: group7
```

Services must select pods through stable labels. Do not use pod IPs directly.

## Configuration Rules

- Use ConfigMaps for non-sensitive configuration.
- Use Secrets for passwords, tokens and client secrets.
- Do not hardcode credentials in Deployment manifests.
- Use Kubernetes Service names and DNS for internal communication.
- Define resource requests and limits for application containers.

## Production Deployment

The production deployment is applied through the main Kustomization:

```bash
kubectl apply --server-side -k ./k8s
```

Do not recursively apply the complete `k8s/` folder with `kubectl apply -R -f k8s/`. That folder also contains templates, examples, archived files and raw configuration files that are not all meant to be deployed directly.

After applying resources, check the cluster:

```bash
kubectl get pods -A
kubectl get svc -A
kubectl get endpoints -A
```

Expected result:

- pods for deployed services are running or becoming ready
- Services exist in the expected namespaces
- Services have endpoints after their pods are ready

## Local Images in kind

Some backend images are built locally and must be loaded into kind before their deployments can start.

Examples:

```bash
docker build -t debian-xfce-xrdp:latest backend/debian
kind load docker-image debian-xfce-xrdp:latest --name group7-cluster

docker build -t desktop:1.0 backend/desktop
kind load docker-image desktop:1.0 --name group7-cluster

docker build -t user-sync:latest backend/user-sync
kind load docker-image user-sync:latest --name group7-cluster
```

If an image was not loaded, the affected pod usually shows `ImagePullBackOff` or `ErrImagePull`.

## Validation Commands

Run the Person 1 validation scripts after deployment:

```bash
./scripts/smoke-test.sh
./scripts/dns-test.sh
./scripts/cluster-test.sh
```

The smoke test checks namespaces, nodes and service endpoints. The DNS test checks internal service discovery. The cluster test checks scaling and pod replacement behavior.

The cluster test can change cluster state because it scales the example deployment and deletes one test pod.

## Scaling Example

The scaling example is stored in:

```text
k8s/base/examples/scaling-deployment.yaml
k8s/base/examples/scaling-service.yaml
```

Manual scaling command:

```bash
kubectl scale deployment scaling-test-deployment --replicas=3 -n backend
kubectl get pods -n backend -l app=scaling-test
```

Scale down again if needed:

```bash
kubectl scale deployment scaling-test-deployment --replicas=1 -n backend
```

## Common Issues

ConfigMap values must be strings. For example, use `"5432"` instead of the number `5432`.

If a Service exists but has no endpoints, check that the Service selector matches the pod labels:

```bash
kubectl get svc <service-name> -n <namespace> -o yaml
kubectl get pods -n <namespace> --show-labels
```

If a pod cannot pull a local image in kind, rebuild the image and load it again with `kind load docker-image`.

## Result

With these standards, the project can be redeployed in a predictable order, team manifests stay consistent, and the professor can validate the cluster foundation using the documented scripts.
