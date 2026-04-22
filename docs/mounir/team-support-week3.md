# Week 3 - Team Support

## Objective

The objective of Week 3 team support was to assist all team members in deploying their first services in the Kubernetes cluster.

This ensures that all componets can be integrated in the next phase of the project.

---

## Team Components

During Week 3, the following components were deployed by team members:

- Desktop Backend (k8s/backend/desktop)
    - includes Dockerfile for custom container image

- Guacamole Layer (k8s/backend/guacamole)
    - guacamole deployment and service
    - guacd deployemnt and service
- NGINX Ingress (k8s/ingress/nginx)
- PostgresSQL Database (k8s/db/postgres)

Each component included: 

- deployment.yaml
- service.yaml

Additional configuration components:

- ConfigMap (k8s/db/configmap.yaml)
- Secret (k8s/db/secret.yaml)
- Ingress configuration (k8s/ingress/nginx/ingress.yaml)

---

## Support Activities

The following support activities were performed:

## 1. Namespace Verification

Ensured that all components were deployed in the correct namespaces:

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

- correct apiVersion (apps/v1)
- correct kind (Deployment)
- proper labels:
    - app
    - tier
- correct container configuration

---

## 3. Service Validation

Checked service.yaml files:

- correct selector matching deployment labels
- correct port configuration
- ClusterIP usage for internal communication

### Configuration Validation

Additional configuration resources were reviewed:

- ConfigMaps:
    - verified correct key-value structure
    - ensured proper usage in deployments

- Secrets:
    - verified creation and usage for sensitive data
    - ensured no hardcore credentials in deployments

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

These were used as initial example for testing ingress functionality.

---

#### 2. Custom NGINX Ingress Configuration (Mounir Support)

The following files were implemented and completed:

- k8s/ingress/nginx/deployment.yaml
- k8s/ingress/nginx/service.yaml
- k8s/ingress/nginx/ingress.yaml

Tasks performed:
- completed missing YAML configurations
- ensured correct service references
- verified routing structure
- prepared ingress for future external access

Command used:
```bash
kubectl get ingress -n ingress
```

Result:

- ingress configuration is defined and ready
- integration with services prepared

### Backend Component Validation

The backend components were reviewed and validated:

#### Guacamole Layer
- verified guacamole.deployment and guacd.deployment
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
- backend components are correctly structured
- deployments ready for integration in next phase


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

- Pods are running successfully
- Service are available inside the cluster

---

## 6. Troubleshooting

Supported debugging of issues such as:

- YAML syntax errors
- incorrect indentation
- wrong namespace configuration
- mismatched labels between Deployment and Service

---

## Result

- All team members successfully deployed at least one service
- Backend services (desktop, guacamole, guacd) are running
- Database service (PostgreSQL) is running
- Ingress-related services are present
- Internal DNS resolution between backend and database components is working

Additional validation confirmed that:
- the Guacamole service responds via HTTP
- the PostgreSQL service is resolvable via internal Kubernetes DNS
- backend-to-database communication pahts are available for integration

The cluster is now ready for component integration in the next phase.

---

## Conclusion

The team is now prepared for the next pahse:

- Integration of componets (Week 4)
- Scaling and high availability (Week 5-6)

The successful deployment of all services confirms that the cluster foundation is working correctly.

---
