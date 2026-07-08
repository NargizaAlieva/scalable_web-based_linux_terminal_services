# Gitea Platform on Kubernetes

## Purpose

The project uses Gitea as a local Git, CI/CD and OCI registry platform. The manifests in `k8s/devops/gitea/` create a small Gitea setup for the local kind cluster.

## Files

- `k8s/namespaces.yaml`
- `k8s/devops/gitea/gitea-pvc.yaml`
- `k8s/devops/gitea/gitea-deployment.yaml`
- `k8s/devops/gitea/gitea-service.yaml`
- `k8s/devops/gitea/gitea-ingress.yaml`
- `k8s/devops/gitea/runner-secret.example.yaml`
- `k8s/devops/gitea/runner-pvc.yaml`
- `k8s/devops/gitea/runner-deployment.yaml`

## Deploy Gitea

```bash
kubectl apply -f k8s/namespaces.yaml
kubectl apply -f k8s/devops/gitea/gitea-pvc.yaml
kubectl apply -f k8s/devops/gitea/gitea-deployment.yaml
kubectl apply -f k8s/devops/gitea/gitea-service.yaml
kubectl apply -f k8s/devops/gitea/gitea-ingress.yaml
```

Verify:

```bash
kubectl get pods,svc,ingress,pvc -n gitea
```

## Local Access

Add a local host entry if the ingress controller routes through `127.0.0.1`:

```bash
127.0.0.1 gitea.local
```

Open:

```text
http://gitea.local/
```

The first Gitea setup is completed in the browser. Use local development credentials only.

## Actions Runner

Create a runner token in Gitea:

```text
Site Administration -> Actions -> Runners
```

Create the runner secret locally:

```bash
kubectl create secret generic gitea-runner-secret \
  --from-literal=GITEA_RUNNER_REGISTRATION_TOKEN=<runner-token> \
  -n gitea
```

Then deploy the runner:

```bash
kubectl apply -f k8s/devops/gitea/runner-pvc.yaml
kubectl apply -f k8s/devops/gitea/runner-deployment.yaml
```

Verify:

```bash
kubectl get pods -n gitea
kubectl logs deployment/gitea-runner-deployment -n gitea -c runner
```

## OCI Registry Usage

Gitea packages are enabled in the deployment. After creating a user and repository, images can be pushed to the Gitea package registry with a personal access token.

Manual example:

```bash
docker login gitea.local
docker tag desktop:latest gitea.local/<user>/<repository>/desktop:latest
docker push gitea.local/<user>/<repository>/desktop:latest
```

For local kind testing without TLS, additional Docker daemon configuration may be required to allow `gitea.local` as an insecure registry.

## Registry Use From Gitea Actions

The automated workflow is `.gitea/workflows/build-deploy.yaml`. It expects these repository secrets:

- `GITEA_REGISTRY`
- `GITEA_USERNAME`
- `GITEA_TOKEN`
- `KUBECONFIG_B64`

The workflow runs on push, pull request and manual dispatch. Pull requests and branch pushes build the project images for validation. Pushes to `main` also log in to `GITEA_REGISTRY`, push the images under the configured Gitea user or organization, decode `KUBECONFIG_B64` and apply the production Kustomization:

```bash
kubectl apply --server-side -k ./k8s
```

Successful workflow evidence should show:

- Docker login completed
- `desktop`, `user-sync`, `keycloak-debian13` and `postgres-debian13` images built
- commit-SHA image tags pushed
- `latest` image tags pushed
- version tags pushed for Keycloak and PostgreSQL
- Kubernetes manifests applied without dry-run
- pods listed at the end of the deploy job

The Kubernetes manifests currently still use local image names so the documented kind deployment can keep using images loaded with `kind load docker-image`. A full registry-based rollout should only update those image references after the registry path and image pull access from kind nodes are confirmed.

If one of the expected Dockerfiles is removed or renamed, the workflow should fail and the image list must be reviewed manually.

## Manual Setup Still Required

- Complete the first Gitea web setup.
- Create or import the project repository.
- Create a runner registration token.
- Create personal access tokens for Git and OCI registry pushes.
- Add the required repository secrets for `.gitea/workflows/build-deploy.yaml`.
- Configure local Docker if `gitea.local` is used without TLS.
