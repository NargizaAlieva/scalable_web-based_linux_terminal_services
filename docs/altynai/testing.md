# Testing

## 1. Purpose

This document describes the validation process of the Guacamole layer after deployment.

The objective is to ensure that the system components are running correctly and that the web interface is accessible.

---

## 2. Testing Objectives

The testing process focuses on verifying:

- successful creation of Kubernetes resources  
- correct execution of containers  
- availability of internal services  
- accessibility of the Guacamole web interface  

---

## 3. Validation Steps

### 3.1 Pod Status

The first step is to verify that all pods are running:

kubectl get pods -n backend

Expected result:

- guacd pod in Running state  
- guacamole pod in Running state  

---

### 3.2 Service Availability

Next, the services are checked:

kubectl get svc -n backend

Expected result:

- service for guacd available  
- service for guacamole available  

---

### 3.3 Browser Access

To test user access, port forwarding is used:

kubectl port-forward svc/guacamole 8080:8080 -n backend

Then the following address is opened in the browser:

http://localhost:8080/guacamole

The Guacamole login interface should be displayed.

---

## 4. Results

The validation confirms that:

- all pods are running without errors  
- services are correctly configured  
- communication between components is functional  
- the web interface is accessible  

---

## 5. Interpretation

The successful validation indicates that the Guacamole layer is fully operational at the access level.

Although the backend desktop connection is not yet integrated, the system is ready for the next phase of development.

---

## 6. Conclusion

The testing process confirms that the deployment of the Guacamole layer was successful.

All required components function as expected, and the system is prepared for further integration and extension.