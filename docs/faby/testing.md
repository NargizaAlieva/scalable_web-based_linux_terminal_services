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
