# Setup (Week 1)

## Overview

This document introduces the core concepts of the authentication and database layer used in the system.

The goal is to understand how user identity and data storage are handled in a cloud-based environment.

---

## Authentication

Authentication is the process of verifying the identity of a user.

In this project, authentication is handled using Keycloak, which provides:

- secure login functionality
- user and role management
- token-based authentication

---

## Keycloak

Keycloak is an identity and access management system.
Keycloak uses token-based authentication (e.g., access tokens) to allow services to verify user identity without storing credentials.

It acts as a centralized service that:

- stores user credentials
- manages login sessions
- provides authentication tokens for other services

---

## Database

A database is used to store structured data required by the system.

PostgreSQL is used in this project because it is:

- reliable and widely used
- suitable for production environments
- capable of handling structured data efficiently

---

## Role of Database in the System

PostgreSQL stores:

- user-related data
- system configuration
- session-related information

It acts as the persistent data layer of the platform.

---

## Persistence

Containers are ephemeral by default, meaning data is lost when they restart.

To prevent data loss, persistent storage is required.

In Kubernetes, this is achieved using:

- Persistent Volumes (PV)
- Persistent Volume Claims (PVC)

---

## Week 1 Goal

The goal of Week 1 is to understand:

- authentication and identity management
- database fundamentals
- importance of persistence in container-based systems

This knowledge prepares the system for deployment in the following weeks.