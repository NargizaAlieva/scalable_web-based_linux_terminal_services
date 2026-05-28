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

kubectl port-forward svc/guacamole-service 8080:8080 -n backend

Then the following address is opened in the browser:

http://localhost:8080/guacamole

The Guacamole login interface should be displayed.

---

### 3.4 RDP Connection Test

After accessing the Guacamole interface, a predefined connection is available.

The connection is configured to use the RDP protocol and connects to the desktop backend via:

desktop-service:3389

Login credentials:

- Guacamole login:
  username: guacuser  
  password: guacpass  

- Desktop session:
  username: desktopuser  
  password: desktoppass  

Expected result:

- the connection is visible in the interface  
- selecting the connection opens a remote desktop session  
- the XFCE desktop environment loads successfully in the browser  

---

## 4. Results

The validation confirms that:

- all pods are running without errors  
- services are correctly configured  
- communication between Guacamole and guacd is functional  
- the web interface is accessible  
- a successful RDP connection to the desktop backend is established  
- the XFCE desktop environment loads correctly in the browser 

---

## 5. Interpretation

The successful validation indicates that the Guacamole layer is fully operational.

The system not only provides browser-based access, but also establishes a working connection to the desktop backend.

This confirms that end-to-end communication within the system is functional.

---

## 6. Conclusion

The testing process confirms that the deployment of the Guacamole layer was successful.

All required components function as expected, and the system is prepared for further integration and extension.

## Week 4 Result

In Week 4, the Guacamole layer was successfully integrated with the desktop backend.

A working remote desktop session was established through the browser,
confirming end-to-end communication between all system components.
The XFCE desktop environment was successfully displayed in the browser.

# Week 5 – Guacamole User-to-Desktop Mapping

## Objective

Implement static user-to-desktop mapping in Guacamole and validate browser-based desktop access.

## Configuration

Multiple Guacamole users were configured in user-mapping.xml stored inside a Kubernetes ConfigMap.

Configured users:
- guacuser
- alice
- bob

Each user was assigned a separate desktop connection entry.

## Validation

The following checks were performed:

- Guacamole ConfigMap mounted successfully
- Multiple users visible in user-mapping.xml
- Guacamole deployment restarted successfully
- Users could log in with assigned credentials
- Desktop connections appeared correctly
- XFCE desktop opened through browser-based RDP connection