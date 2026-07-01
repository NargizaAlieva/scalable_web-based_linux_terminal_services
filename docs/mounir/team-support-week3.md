# Week 3 - Team Support

## Objective

The goal in Week 3 was to help the team deploy their first services into the Kubernetes cluster.

This made it possible to start integrating the different components in the next phase.

---

## Team Components

During Week 3, the following components were deployed by team members:

- Desktop Backend (`k8s/backend/desktop`)
    - includes a Dockerfile for the custom container image

- Guacamole Layer (`k8s/backend/guacamole`)
    - Guacamole deployment and service
    - guacd deployment and service
- NGINX Ingress (`k8s/ingress/nginx`)
- PostgreSQL Database (`k8s/db/postgres`)

Each component included: 

- `deployment.yaml`
- `service.yaml`

Additional configuration components:

- ConfigMap (`k8s/db/configmap.yaml`)
- Secret (`k8s/db/secret.yaml`)
- Ingress configuration (`k8s/ingress/nginx/ingress.yaml`)

---

## Support Activities

The following support activities were performed:

## 1. Namespace Verification

Checked that all components were deployed in the correct namespaces:

- backend -> Desktop, Guacamole
- ingress -> NGINX
- db -> PostgreSQL
- auth -> authentication services

Command used:
```bash
kubectl get namespaces
```

---

## 2. Deployment Validation

Checked the structure of deployment.yaml files:

- correct `apiVersion` (`apps/v1`)
- correct `kind` (`Deployment`)
- proper labels:
    - app
    - tier
- correct container configuration

---

## 3. Service Validation

Checked service.yaml files:

- correct selector matching deployment labels
- correct port configuration
- `ClusterIP` usage for internal communication

### Configuration Validation

Additional configuration resources were reviewed:

- ConfigMaps:
    - verified correct key-value structure
    - ensured proper usage in deployments

- Secrets:
    - verified creation and usage for sensitive data
    - checked that credentials were not hardcoded in deployments

Commands used:
```bash
kubectl get configmap -n db
kubectl get secret -n db
```

### Ingress Validation

Two types of ingress-related configurations were present:

#### 1. Team-provided test configurations
- k8s/ingress/hello-ingress.yaml
- k8s/ingress/test-app.yaml

These were used as first examples for testing ingress routing.

---

#### 2. Custom NGINX Ingress Configuration (Mounir Support)

The following files were completed:

- k8s/ingress/nginx/deployment.yaml
- k8s/ingress/nginx/service.yaml
- k8s/ingress/nginx/ingress.yaml

Tasks performed:
- completed missing YAML configurations
- ensured correct service references
- verified routing structure
- prepared ingress for external access tests

Command used:
```bash
kubectl get ingress -n ingress
```

Result:

- ingress configuration is defined
- service integration is prepared

### Backend Component Validation

The backend components were reviewed and validated:

#### Guacamole Layer
- verified Guacamole and guacd deployments
- ensured both services are properly defined
- checked communication between guacamole and guacd

Command used:
```bash
kubectl get pods -n backend
kubectl get svc -n backend
```

#### Desktop Backend

- verified Dockerfile for desktop container
- ensured compatibility with Kubernetes deployment
- confirmed that container image can be built and used

Result:
- backend components have the expected structure
- deployments are ready for the next integration phase


---

## 4. Deployment Execution Support

Assisted team members with applying configurations:
```bash
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
```

---

## 5. Verification of Running Services

Validated deployments using:

```bash
kubectl get pods -n <namespace>
kubectl get svc -n <namespace>
```

Result:

- Pods are running
- Services are available inside the cluster

---

## 6. Troubleshooting

Supported debugging of issues such as:

- YAML syntax errors
- incorrect indentation
- wrong namespace configuration
- mismatched labels between Deployment and Service

---

## Result

- All team members deployed at least one service
- Backend services (desktop, guacamole, guacd) are running
- Database service (PostgreSQL) is running
- Ingress-related services are present
- Internal DNS resolution between backend and database components is working

Additional validation confirmed that:
- the Guacamole service responds via HTTP
- the PostgreSQL service is resolvable via internal Kubernetes DNS
- backend-to-database communication paths are available for integration

The cluster is now ready for component integration in the next phase.

---

## Conclusion

The team is now prepared for the next phase:

- Integration of components (Week 4)
- Scaling and high availability (Week 5-6)

The service deployments confirm that the cluster foundation is working for the next project steps.

---
