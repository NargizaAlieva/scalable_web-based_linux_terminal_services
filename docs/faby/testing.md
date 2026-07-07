# Testing – Week 1

## Goal
The goal of Week 1 is to verify understanding of:
- NGINX Ingress
- Load balancing
- TLS basics

## Basic Test with NGINX
A simple test service can be started with:

docker run -d -p 8080:80 nginx

## Check Running Containers
docker ps

## Browser Test
Open the following URL in the browser:

http://localhost:8080

If the NGINX welcome page appears, the service is reachable.

## Note
This is only a basic local Docker test and is separate from the Kubernetes ingress deployment used in later weeks.


## Future Tests
In later weeks, the following tests will be required:
- routing to the correct backend service
- external browser access
- HTTPS access with TLS
- traffic distribution across replicas
- failover if one ingress pod is stopped

## Expected Result
The role of the ingress layer is documented and the future testing strategy is identified.





# Week 2 – Basic Access Test

## Existing Ingress
The cluster already contained an ingress resource:

- Name: hello-ingress
- Namespace: ingress
- Host: hello.local
- Backend service: hello-service

Verification commands:
kubectl get ingress -A
kubectl describe ingress hello-ingress -n ingress
kubectl get svc -n ingress
kubectl get pods -n ingress

## Basic Access Test
The basic access test was executed with:

curl -H "Host: hello.local" http://localhost

## Result
The request returned the Hello World page from the backend application.

This confirms that:
- the ingress controller is reachable
- host-based routing works
- traffic is forwarded to the backend service
- the Week 2 objective is achieved





# Week 3 – Routing Test

## Verification Commands
The following commands were used:

kubectl get pods -n ingress
kubectl get svc -n ingress
kubectl get ingress -A
curl -H "Host: hello.local" http://localhost

## Result
The curl request returned the Hello World page from the backend service.

The response confirmed:
- the ingress controller was reachable
- the host rule `hello.local` matched correctly
- the request was routed to `hello-service`
- the backend pod answered successfully

## Conclusion
Week 3 routing was tested successfully.


## Browser Test
The browser test was executed with:

http://hello.local

## Observed Result
The browser displayed a backend demo page showing:
- server address
- server name (pod)
- date and URI

This confirmed that the request was successfully routed to the backend service.

## Important Note
Accessing `http://localhost` returned **404 Not Found**, which is expected because the ingress rule is configured for the host `hello.local`, not `localhost`.

## Deliverables – Week 3
- ✅ ingress.yaml applied
- ✅ backend service reachable
- ✅ routing works






# Week 4 – Guacamole Browser Access Test

## Objective
The goal of the test was to verify that the Guacamole web interface is reachable through the NGINX Ingress Controller.

## Verification Commands
The following commands were used:

kubectl get pods -n backend
kubectl get svc -n backend
kubectl get ingress -A

## Direct Service Test
Before testing ingress access, the Guacamole service was tested using port-forwarding:

kubectl port-forward svc/guacamole 8090:8080 -n backend

The browser was opened at:

http://localhost:8090/guacamole

Result:
The Guacamole login page was displayed.

## Ingress Browser Test
The Guacamole route was tested in the browser using:

http://hello.local/guacamole

Result:
The Guacamole login page was successfully displayed.

## Login Test

A login attempt was performed through the integrated authentication flow.

Access path:

```text
http://hello.local/guacamole/
→ Keycloak Login
→ Guacamole
→ Desktop Connection
```

Result:

The authentication flow completed successfully using Keycloak OpenID Connect (OIDC).

After successful authentication, Guacamole displayed the available desktop connection and granted access according to the permissions stored in the PostgreSQL database.

## Interpretation

The ingress route works correctly because Guacamole is reachable through the configured ingress path.

Authentication is now fully integrated with Keycloak using OIDC.

User permissions and desktop access are managed through the Guacamole PostgreSQL database.

The complete authentication and authorization flow is operational.

## Deliverables – Week 4

✅ Browser access to Guacamole works

✅ Ingress route `/guacamole` works

✅ Keycloak OIDC authentication works

✅ Guacamole authorization works

✅ PostgreSQL-backed user permissions work








## Week 5 – Guacamole OIDC Integration and Ingress Validation

### Objective

Validate the complete authentication flow between Keycloak, Guacamole and PostgreSQL through Kubernetes Ingress.

### Architecture

Authentication flow:

Keycloak OIDC Login → Guacamole Authentication → PostgreSQL Permissions → XFCE Desktop Access

### Configuration

The local Kubernetes environment was recreated using the updated kind cluster configuration.

The following components were deployed:

* Keycloak Identity Provider
* PostgreSQL Database
* Guacamole Web Application
* Guacd Service
* NGINX Ingress Controller

A dedicated Guacamole database (`guacamole_db`) was created and initialized using the official Guacamole schema and demo data.

### Test Procedure

Accessed:

http://hello.local/guacamole/

Authentication flow:

1. User accesses Guacamole.
2. User is redirected to Keycloak.
3. User authenticates through OpenID Connect (OIDC).
4. Guacamole retrieves user permissions from PostgreSQL.
5. The XFCE Desktop connection becomes available.
6. Desktop session opens successfully.

### Results

* Guacamole web interface loaded successfully.
* Keycloak authentication completed successfully.
* PostgreSQL-backed permissions were loaded correctly.
* XFCE Desktop connection appeared in the Guacamole dashboard.
* Desktop session launched successfully.

### Deliverables – Week 5

✅ Ingress routing operational

✅ Keycloak OIDC authentication operational

✅ PostgreSQL-backed Guacamole authentication operational

✅ XFCE Desktop accessible through Guacamole

✅ End-to-end authentication flow validated




## Week 6 – Ingress Scaling and High Availability Test

### Objective

Evaluate the scalability of the NGINX Ingress Controller and analyze its behavior in a multi-node Kubernetes cluster.

### Environment

The cluster was deployed using:

* 1 Control Plane Node
* 3 Worker Nodes

All worker nodes were configured with:

```bash
kubectl label node group7-cluster-worker ingress-ready=true
kubectl label node group7-cluster-worker2 ingress-ready=true
kubectl label node group7-cluster-worker3 ingress-ready=true
```

### Scaling Test

The ingress controller deployment was scaled from 1 replica to 3 replicas:

```bash
kubectl scale deployment ingress-nginx-controller --replicas=3 -n ingress-nginx
```

### Results

During the initial scaling attempt, Kubernetes created additional ingress controller pods, but only one pod became fully available.

Observed state during the first test:

- 1 ingress controller pod running
- 2 ingress controller pods pending

The pending state was caused by host port conflicts and node selector restrictions in the local Kind environment.

### Accessibility Verification

After scaling, the application remained accessible:

```bash
curl -I http://hello.local/guacamole/
```

Result:

```text
HTTP/1.1 200
```

The ingress controller continued serving requests correctly.


### Interpretation

The initial scaling test demonstrated a limitation of the local Kind environment.

Because the ingress controller was originally configured to run only on the control-plane node and used host ports 80 and 443, additional replicas could not be scheduled successfully.

This was not a failure of Kubernetes scaling, but a deployment constraint caused by the initial ingress placement strategy.

This limitation was resolved during the final project phase by updating the ingress configuration, removing the control-plane-only scheduling restriction, scaling the NGINX Ingress Controller to four replicas, and distributing the pods across the control-plane node and the three worker nodes.

### Deliverables – Week 6

✅ Multi-replica scaling attempt completed

✅ Scheduler behavior analyzed

✅ Cluster limitations identified

✅ Application accessibility preserved during testing






## Week 7 – Failover Testing

### Objective

Verify that the system remains accessible after an ingress controller failure.

### Initial Verification

The ingress controller pod was running correctly:

```bash
kubectl get pods -n ingress-nginx -o wide
```

The application was accessible:

```bash
curl -I http://hello.local/guacamole/
```

Result:

```text
HTTP/1.1 200
```

### Failover Test

The ingress controller pod was manually deleted:

```bash
kubectl delete pod ingress-nginx-controller-77d7f95bc4-zvdnr -n ingress-nginx
```

### Recovery Verification

Kubernetes automatically created a replacement ingress controller pod.

The new pod reached the Running state:

```bash
kubectl get pods -n ingress-nginx -o wide
```

The application endpoint was tested again:

```bash
curl -I http://hello.local/guacamole/
```

Result:

```text
HTTP/1.1 200
```

### Interpretation

The test confirmed that Kubernetes automatically recovers from ingress controller pod failures.

The replacement pod was created without manual intervention and service availability was maintained throughout the test.

### Deliverables – Week 7

✅ Ingress pod failure simulated

✅ Automatic pod recreation verified

✅ Application remained accessible

✅ Kubernetes self-healing confirmed






## Week 8 – Entry Layer Documentation

### Objective

Provide complete documentation of the ingress entry layer, including routing behavior and access instructions.

### Routing Diagram

```text
User Browser
      |
      v
NGINX Ingress Controller
      |
      +----------------------+
      |                      |
      v                      v
Guacamole               Keycloak
      |                      |
      +----------+-----------+
                 |
                 v
           PostgreSQL
                 |
                 v
          XFCE Desktop

Routing Description

The NGINX Ingress Controller acts as the single entry point to the application.

Configured routes:

| Host           | Path       | Destination       |
| -------------- | ---------- | ----------------- |
| hello.local    | /guacamole | Guacamole Service |
| keycloak.local | /          | Keycloak Service  |


Authentication flow:

1. User accesses Guacamole through the ingress route.
2. Guacamole redirects the user to Keycloak.
3. Keycloak authenticates the user using OIDC.
4. Guacamole retrieves user permissions from PostgreSQL.
5. The user gains access to the XFCE Desktop connection.

Access Instructions
Guacamole Access

Open:

http://hello.local/guacamole/

Demo credentials:

Username: testuser
Password: test123

Keycloak Administration

Open:

https://keycloak.local

Administrator credentials:

Username: admin
Password: admin123


Verification

The following checks were performed:

curl -I http://hello.local/guacamole/
curl -I http://keycloak.local
curl -I http://gitea.local

Results:

HTTP 200 returned for Guacamole
HTTP 308 redirect returned for Keycloak (HTTP → HTTPS).
HTTP 405 returned for Gitea (service reachable, HEAD method not allowed).



All application components were running successfully:

* Ingress Controller
* Keycloak
* Guacamole
* guacd
* PostgreSQL
* XFCE Desktop
* Gitea
* Deliverables – Week 8

✅ Routing diagram completed

✅ Access instructions documented

✅ Entry layer fully documented


The NGINX Ingress Controller was running with four replicas distributed across the cluster nodes.




# Final Project Update

## OpenID Authentication

During final testing, an OpenID Connect issue between Guacamole and Keycloak was identified. Guacamole rejected the authentication token because the issuer URL did not match the issuer returned by Keycloak.

The issue was caused by a mismatch between HTTP and HTTPS in the OpenID issuer configuration.

The Guacamole OpenID configuration was updated so that the issuer and authorization endpoint matched the Keycloak HTTPS issuer.

After this correction, login with `testuser / test123` worked successfully and the XFCE Desktop was accessible through Guacamole.


## PostgreSQL Recovery

During the final deployment, two PostgreSQL replicas entered the `CrashLoopBackOff` state.

After troubleshooting, the root cause was identified as insufficient disk space on the development machine.

Unused Docker resources were removed to free disk space. After restarting the affected components, the CloudNativePG cluster returned to a healthy state and all three PostgreSQL instances were running successfully again.


## Ingress High Availability

The NGINX Ingress layer was upgraded to support High Availability (HA).

The Ingress Controller was scaled from one to four replicas to satisfy the project's High Availability requirements.

A PodDisruptionBudget (PDB) with `minAvailable: 3` was added to ensure that at least three controller pods remain available during maintenance operations or unexpected failures.

The Ingress configuration was validated by:
- verifying that the four controller replicas were running;
- confirming that the replicas were distributed across different worker nodes;
- deleting one Ingress controller pod and verifying that a replacement pod was created automatically;
- testing that Guacamole, Keycloak and Gitea remained accessible after the failure simulation.

These tests confirmed that the Ingress layer provides High Availability and continues serving requests even if one of the four controller pods fails.

The four ingress controller pods were distributed across the control-plane node and all three worker nodes.


## Final Validation

The complete Kubernetes deployment was validated successfully after the final configuration updates.

The following components were tested:

- PostgreSQL cluster
- Keycloak authentication
- Guacamole
- XFCE Desktop
- NGINX Ingress
- Gitea
- High Availability configuration

The final validation confirmed that all services were operational and accessible after the applied configuration updates.



## Use of Artificial Intelligence

### AI Tool

ChatGPT (OpenAI)

### Purpose

Artificial Intelligence was used throughout the project as a technical assistant to support troubleshooting, configuration, validation and documentation.

ChatGPT was used to assist with:

- understanding Kubernetes concepts and deployment strategies;
- analysing Docker, Kubernetes, PostgreSQL, CloudNativePG and Keycloak logs;
- troubleshooting OpenID Connect authentication between Guacamole and Keycloak;
- debugging networking and NGINX Ingress High Availability issues;
- validating Kubernetes deployments and testing procedures;
- improving the clarity and structure of the project documentation.

### Personal Contribution

Artificial Intelligence was used as a supporting tool for analysis and explanations.

All Kubernetes commands, configuration changes, debugging steps, deployment updates, validation tests and documentation were carried out manually by me.

Every proposed solution was verified before being applied to the project.
