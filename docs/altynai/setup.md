# Setup Documentation (Week 1)

## Overview

This document describes the initial preparation and research for the Guacamole layer of the project.

The purpose of this layer is to provide browser-based access to remote desktop sessions within the Kubernetes-based system.

Week 1 focuses on understanding the role of Apache Guacamole and guacd, as well as preparing the technical basis for deployment in later stages.

## Core Technologies

### Apache Guacamole

Apache Guacamole is a clientless remote desktop gateway.
It allows users to connect to remote systems directly through a web browser without installing any local client software.

This is suitable for the project because the overall goal is to provide browser-based access to Linux desktop environments.

### guacd

guacd is the proxy daemon used by Apache Guacamole.
It is responsible for handling protocol communication between the Guacamole web application and the target remote systems.

In this project, guacd is needed to forward remote desktop traffic between the browser-based access layer and the desktop backend.

## Supported Protocols

Apache Guacamole supports multiple protocols, including:

- RDP
- VNC
- SSH

For this project, the most relevant protocol is RDP, because the desktop backend is expected to provide Linux desktop access through xrdp.

## Week 1 Goal

The goal of Week 1 is not full implementation, but technical preparation.

This includes:
- researching Apache Guacamole and guacd
- understanding their role in the system
- preparing a deployment concept for Kubernetes
- identifying the expected connection flow to the desktop backend

## Preparation Outcome

At the end of Week 1, the function of the Guacamole layer was analyzed and the required components for deployment were identified.

This preparation creates the basis for Week 2, in which guacd and Guacamole are deployed and validated in the Kubernetes cluster.

---

# Setup Update (Week 2)

In Week 2, the Guacamole layer was prepared for deployment in Kubernetes.

The guacd and Guacamole images were configured and deployed using Kubernetes Deployment and Service resources.

Internal communication between components was established using Kubernetes DNS.

All required resources were applied in the `backend` namespace, providing a working base for further configuration in Week 3.

---

# Setup Update (Week 3)

In Week 3, the system was prepared for a basic RDP connection.

The desktop backend image was built and loaded into the Kubernetes cluster, and the desktop deployment was applied.

Guacamole and guacd were deployed together with a ConfigMap providing connection configuration.

The system is configured to connect to the desktop backend via:

desktop-service:3389

All required components are now prepared for establishing a browser-based remote desktop connection.

## Guacamole OIDC Secret

Before deploying Guacamole, create the OIDC secret locally:

```bash
kubectl create secret generic guacamole-oidc-secret \
  --from-literal=OPENID_CLIENT_SECRET=<client-secret> \
  -n backend