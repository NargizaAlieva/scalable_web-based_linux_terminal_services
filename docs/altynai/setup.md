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