# Testing

## Overview

This document describes the validation of the PostgreSQL deployment and its internal connectivity within the Kubernetes cluster.

The testing focuses on verifying that the database is correctly deployed, accessible within the cluster, and ready for integration with other system components.

---

# PostgreSQL Testing and Verification (Week 2)

## Pod Verification

Command:
```bash
kubectl get pods -n db
```

Result:

* PostgreSQL pod is in Running state
* no restarts observed

---

## Service Verification

Command:
```bash
kubectl get svc -n db
```

Result:

* `postgres-servic`e created successfully
* type: ClusterIP
* port 5432 exposed for internal access

---

## Internal Connectivity Test

A temporary PostgreSQL client pod was created:

```bash
kubectl run postgres-client --rm -it --image=postgres:16 -n db -- bash
```

Inside the container, a connection test was performed:

```bash
psql -h postgres-service -U postgres_user -d postgres_db
```

Result:

* connection established successfully
* PostgreSQL prompt displayed
* database accessible from within the cluster

---

## Verification Results

The testing confirms that:

* Kubernetes Service routing is functioning correctly
* DNS resolution (postgres-service) is working
* PostgreSQL accepts internal connections
* authentication via configured credentials is successful

---

## Summary (Week 2)

The PostgreSQL deployment is fully operational and accessible within the Kubernetes cluster.

All required connectivity and functionality checks have been successfully validated. The database is ready for integration with authentication and backend components in the next development stages.
