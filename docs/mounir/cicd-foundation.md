# Gitea Actions CI/CD Foundation

## Purpose

The CI/CD foundation gives the team a shared starting point for validation, image builds and Kubernetes deployment steps in Gitea Actions. It is intentionally small so each team member can extend it for their own layer.

## Files

- `.gitea/workflows/validate.yaml`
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

## Manual Setup Still Required

- Deploy Gitea from `k8s/devops/gitea/`.
- Create the runner registration token in the Gitea UI.
- Create `gitea-runner-secret` in the `gitea` namespace.
- Push the repository to Gitea so workflows are visible.
- Replace example image names and deployment commands when team-specific pipelines are added.
