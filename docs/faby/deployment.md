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
