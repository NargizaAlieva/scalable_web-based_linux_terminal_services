# Deployment – Week 1

## Role of NGINX Ingress
NGINX Ingress serves as the entry layer of the platform. It accepts incoming browser traffic and forwards requests to the correct backend service.

## Load Balancer Function
A load balancer distributes incoming traffic across multiple services or replicas. This improves scalability and availability.

Example:
Client -> NGINX Ingress -> Service A / Service B

## Ingress Routing
Ingress defines routing rules, for example:
- /guacamole -> Guacamole service
- /auth -> authentication service

## Example with Docker
A simple NGINX container can be started with:

docker run -d -p 8080:80 nginx

This allows testing a basic web entry point.

## Week 1 Goal
For Week 1, the objective is to understand the deployment role of NGINX Ingress and the purpose of load balancing in the final architecture.

## TLS (HTTPS)

In later stages, TLS will be configured to secure access using HTTPS.





# Week 2 – Ingress Controller Deployment

## Environment Check
The Kubernetes cluster was verified before deployment:
- kubectl client available
- kind cluster available
- nodes in Ready state
- required namespaces already present

## Ingress Controller Status
The namespace `ingress-nginx` already existed and the NGINX Ingress Controller deployment was present.

Verification commands:
kubectl get pods -n ingress-nginx
kubectl get deployments -n ingress-nginx
kubectl get svc -n ingress-nginx

Result:
- ingress-nginx-controller pod was running
- deployment was available
- service was exposed as LoadBalancer

## Issue Found
The ingress controller pod was initially scheduled on a worker node, while the host ports 80 and 443 were exposed through the control-plane node.

This caused basic access from localhost to fail.

## Fix Applied
The control-plane node was labeled with `ingress-ready=true`, and the ingress controller was restarted so that it runs on the correct node.

Commands used:
kubectl label node group7-cluster-control-plane ingress-ready=true
kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type='merge' -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}'
kubectl rollout restart deployment ingress-nginx-controller -n ingress-nginx
kubectl rollout status deployment ingress-nginx-controller -n ingress-nginx

## Final Result
The ingress controller pod was running on:
group7-cluster-control-plane


## Week 2 Summary

During Week 2, the NGINX Ingress Controller was verified and tested. A scheduling issue was identified because the controller pod was running on a worker node instead of the control-plane node exposing ports 80 and 443. After correcting the placement, basic access worked successfully via the existing ingress resource `hello-ingress`.

## Deliverables – Week 2

- ✅ Ingress controller running
- ✅ Controller pods in Running state
- ✅ Basic access test successful






# Week 3 – Ingress Routing Configuration

## Objective
The goal of Week 3 was to create and verify ingress-based routing.

## Resources Applied
The following manifests were applied:

kubectl create namespace ingress
kubectl apply -f k8s/ingress/test-app.yaml
kubectl apply -f k8s/ingress/hello-ingress.yaml

## Created Resources
The following resources were created in the `ingress` namespace:
- deployment: hello-app
- service: hello-service
- ingress: hello-ingress

## Ingress Configuration
The ingress was configured with:
- host: hello.local
- path: /
- backend: hello-service:80

## Routing Result
The routing worked successfully. Requests sent with the host `hello.local` were forwarded to the backend application through the NGINX Ingress Controller.


## Issue and Fix
After recreating the cluster, the routing initially failed because the ingress controller was running on a worker node instead of the control-plane node exposing ports 80 and 443.

After correcting the node placement, the routing worked successfully.


## Deliverables – Week 3
- ✅ ingress.yaml applied
- ✅ backend service connected
- ✅ routing works





## Week 3 Summary
During Week 3, the ingress resources were created and applied successfully. The routing configuration using `hello.local` and `hello-service` worked correctly, and the NGINX Ingress Controller forwarded requests to the backend application as expected.







# Week 4 – Guacamole Ingress Route

## Objective
The goal of Week 4 was to connect the Guacamole web application to the external ingress route.

## Service Information
The Guacamole web application is deployed in the `backend` namespace.

Service used:
- service name: guacamole
- port: 8080
- namespace: backend

## Ingress Configuration
An ingress route was created for:

http://hello.local/guacamole

The route forwards browser requests to the internal Kubernetes service:

guacamole:8080

## Issue and Fix
The first configuration returned `503 Service Temporarily Unavailable` because the ingress was created in the wrong namespace.

The issue was fixed by creating the Guacamole ingress in the `backend` namespace, where the Guacamole service is located.

## Result
The Guacamole login page was successfully displayed in the browser.

## Deliverables – Week 4
- ✅ Guacamole route `/guacamole` configured
- ✅ External browser access enabled
- ✅ Browser access works








# Week 5 – HTTPS Configuration

## Objective
Enable secure HTTPS access using TLS.

## TLS Setup
A self-signed TLS certificate was generated and stored as a Kubernetes secret.

## Ingress Configuration
TLS was enabled in the ingress using:

- host: hello.local
- secret: hello-tls

## Result
The application is accessible via:

https://hello.local/guacamole

## Note
A browser warning appears because a self-signed certificate is used.

## Deliverables – Week 5
- ✅ TLS configured
- ✅ HTTPS enabled
- ✅ Secure access works
