# Setup – Week 1

## Topic
NGINX Ingress and TLS Basics

## Project Context
The project aims to provide scalable web-based Linux terminal services using Kubernetes, NGINX Ingress, Apache Guacamole, Debian, XFCE and XRDP.

## My Role
Person 2 is responsible for:
- Ingress
- Load Balancer
- TLS / HTTPS access

## What is Ingress?
Ingress is a Kubernetes resource that manages external access to services inside a cluster. It usually provides HTTP and HTTPS routing.

## What is NGINX Ingress?
NGINX Ingress is an Ingress Controller based on NGINX. It receives external traffic and routes requests to the correct internal service.


## What is TLS?
TLS stands for Transport Layer Security. It secures communication between client and server and is the basis of HTTPS.

## Why is TLS important?
TLS protects credentials and session data during transmission.

## Architecture Overview

User → NGINX Ingress → Backend Services (Guacamole, Auth, etc.)
