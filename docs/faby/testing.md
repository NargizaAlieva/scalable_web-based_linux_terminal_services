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

Kubernetes successfully created additional ingress controller pods.

Observed state:

* 1 ingress controller pod running
* 2 ingress controller pods pending

Scheduler events reported:

* host port conflicts on ports 80 and 443
* node affinity and selector restrictions

Example scheduler message:

```text
0/4 nodes are available:
1 node(s) didn't have free ports for the requested pod ports,
3 node(s) didn't match Pod's node affinity/selector.
```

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

The scaling test demonstrated a limitation of the local Kind environment.

Because the ingress controller is configured to run on the control-plane node and uses host ports 80 and 443, additional replicas cannot be scheduled successfully without modifying the current placement strategy.

This behavior does not indicate a failure of Kubernetes scaling, but rather a deployment constraint imposed by the local cluster architecture.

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

Start a port-forward session:

kubectl port-forward -n auth service/keycloak-service 8080:8080

Open:

http://localhost:8080/admin/

Administrator credentials:

Username: admin
Password: admin123


Verification

The following checks were performed:

curl -I http://hello.local/guacamole/
curl -I http://keycloak.local


Results:

HTTP 200 returned for Guacamole
HTTP 308 redirect returned for Keycloak

All application components were running successfully:

* Ingress Controller
* Keycloak
* Guacamole
* guacd
* PostgreSQL
* XFCE Desktop
* Deliverables – Week 8

✅ Routing diagram completed

✅ Access instructions documented

✅ Entry layer fully documented




## Final Update – OpenID and AI Usage

During final testing, an OpenID Connect issue between Guacamole and Keycloak was identified. Guacamole rejected the authentication token because the issuer URL did not match the issuer returned by Keycloak.

The issue was caused by a mismatch between HTTP and HTTPS in the OpenID issuer configuration.

The Guacamole OpenID configuration was updated so that the issuer and authorization endpoint match the Keycloak HTTPS issuer.

After this correction, login with `testuser / test123` worked successfully and the XFCE Desktop was accessible through Guacamole.




### Use of Artificial Intelligence

AI tool used: ChatGPT by OpenAI.

ChatGPT was used as a technical assistant for:
- analyzing Kubernetes, Docker, Keycloak and Guacamole logs;
- understanding CloudNativePG and PostgreSQL errors;
- identifying the OpenID issuer mismatch;
- troubleshooting the Guacamole authentication flow;
- improving the structure of the documentation.

All commands were executed and verified manually by me. The final browser tests were also performed manually.
