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
