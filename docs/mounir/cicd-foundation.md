# Gitea Actions CI/CD Foundation

## Purpose

The CI/CD foundation gives the team a shared starting point for validation, image builds and Kubernetes deployment steps in Gitea Actions. It is kept small so each team member can extend it for their own layer.

## Files

- `.gitea/workflows/validate.yaml`
- `.gitea/workflows/build-deploy.yaml`
- `.gitea/workflows/base-ci-template.yaml`
- `k8s/devops/gitea/runner-deployment.yaml`
- `docs/mounir/gitea-platform.md`

## Validation Workflow

`.gitea/workflows/validate.yaml` runs on push and pull request. It checks:

- shell script syntax in `scripts/`
- Kubernetes foundation YAMLs in `k8s/namespaces.yaml`, `k8s/base/` and `k8s/devops/gitea/`
- important repository paths referenced by README and Mounir documentation

Local equivalent:

```bash
bash -n scripts/*.sh
python3 - <<'PY'
import pathlib
files = [pathlib.Path("k8s/namespaces.yaml")]
files += sorted(pathlib.Path("k8s/base").rglob("*.yaml"))
files += sorted(pathlib.Path("k8s/devops/gitea").rglob("*.yaml"))
for path in files:
    text = path.read_text(encoding="utf-8")
    assert "apiVersion:" in text and "kind:" in text, path
    print(f"checked yaml: {path}")
PY
```

## Base Workflow Template

`.gitea/workflows/base-ci-template.yaml` is a manual template. It shows:

- shell script validation
- Kubernetes manifest checks
- Docker image build example for `backend/desktop`
- dry-run deployment examples with `kubectl apply --dry-run=client`

Before enabling real deployment jobs, the Gitea runner must have:

- Docker access through the runner sidecar
- `kubectl` installed in the runner image or setup step
- a kubeconfig or service account with the required namespace permissions

## Build Push Deploy Workflow

`.gitea/workflows/build-deploy.yaml` is the real CI/CD workflow for the project foundation. It runs validation on pull requests and runs the build, push and deploy flow on pushes to `main`, once the Gitea runner and repository secrets are configured.

The workflow does the following:

- checks out the repository
- verifies that the required Dockerfiles exist
- validates shell scripts and Kubernetes YAML structure
- builds the `desktop`, `user-sync`, `keycloak-debian13` and `postgres-debian13` images
- logs in to the Gitea OCI registry
- pushes images with the commit SHA tag and a stable tag
- decodes a kubeconfig from a Gitea secret
- deploys the Kubernetes manifests with `kubectl apply --server-side -k ./k8s`

Images are tagged like this:

```text
<GITEA_REGISTRY>/<GITEA_USERNAME>/desktop:<commit-sha>
<GITEA_REGISTRY>/<GITEA_USERNAME>/desktop:latest
<GITEA_REGISTRY>/<GITEA_USERNAME>/user-sync:<commit-sha>
<GITEA_REGISTRY>/<GITEA_USERNAME>/user-sync:latest
<GITEA_REGISTRY>/<GITEA_USERNAME>/keycloak-debian13:<commit-sha>
<GITEA_REGISTRY>/<GITEA_USERNAME>/keycloak-debian13:26.6.3
<GITEA_REGISTRY>/<GITEA_USERNAME>/postgres-debian13:<commit-sha>
<GITEA_REGISTRY>/<GITEA_USERNAME>/postgres-debian13:17.2
```

Required Gitea secrets:

- `GITEA_REGISTRY`: registry host, for example `gitea.local`
- `GITEA_USERNAME`: Gitea user or organization used as the image owner
- `GITEA_TOKEN`: personal access token with package push permission
- `KUBECONFIG_B64`: base64 encoded kubeconfig for the target cluster

Create the kubeconfig secret value locally with:

```bash
base64 -w0 ~/.kube/config
```

On macOS, use:

```bash
base64 < ~/.kube/config | tr -d '\n'
```

## Manual Review Still Required

The workflow pushes images to the Gitea registry and applies the Kubernetes manifests. The current Kubernetes manifests still use local image names such as `desktop:1.0`, `user-sync:1.0`, `keycloak-debian13:26.6.3` and `postgres-debian13:17.2`.

For a fully registry-based rollout, those image references should be changed to the pushed Gitea registry image names after the registry path has been confirmed in the local Gitea installation. This was left as a manual review step to avoid breaking the working kind deployment shortly before submission.

## Manual Setup Still Required

- Deploy Gitea from `k8s/devops/gitea/`.
- Create the runner registration token in the Gitea UI.
- Create `gitea-runner-secret` in the `gitea` namespace.
- Push the repository to Gitea so workflows are visible.
- Configure the `GITEA_REGISTRY`, `GITEA_USERNAME`, `GITEA_TOKEN` and `KUBECONFIG_B64` repository secrets.
- Review whether the Kubernetes manifests should switch from local image names to registry image names.
