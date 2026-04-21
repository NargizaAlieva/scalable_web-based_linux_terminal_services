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
