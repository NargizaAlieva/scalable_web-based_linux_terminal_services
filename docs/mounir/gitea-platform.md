# Gitea Platform on Kubernetes

## Purpose

The project requires an internal Git, CI/CD and OCI registry platform. The manifests in `k8s/devops/gitea/` provide a small Gitea installation for the local kind cluster.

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

Gitea packages are enabled in the deployment. After creating a user and repository, container images can be pushed to the Gitea package registry using a personal access token.

Example:

```bash
docker login gitea.local
docker tag desktop:latest gitea.local/<user>/<repository>/desktop:latest
docker push gitea.local/<user>/<repository>/desktop:latest
```

For local kind testing without TLS, additional Docker daemon configuration may be required to allow `gitea.local` as an insecure registry.

## Manual Setup Still Required

- Complete the first Gitea web setup.
- Create or import the project repository.
- Create a runner registration token.
- Create personal access tokens for Git and OCI registry pushes.
- Configure local Docker if `gitea.local` is used without TLS.
