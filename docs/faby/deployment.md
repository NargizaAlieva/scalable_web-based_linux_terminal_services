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
