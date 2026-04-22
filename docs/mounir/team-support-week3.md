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
- All components are running inside the Kubernetes cluster
- The Cluster environment is stable and ready for integration

---

## Conclusion

The team is now prepared for the next pahse:

- Integration of componets (Week 4)
- Scaling and high availability (Week 5-6)

The successful deployment of all services confirms that the cluster foundation is working correctly.

---
