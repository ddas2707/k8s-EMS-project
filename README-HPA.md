# Part 2 -- Kubernetes Horizontal Pod Autoscaling (HPA)

This document records the local implementation of **Kubernetes
Horizontal Pod Autoscaling (HPA)** for the Employee Management System
project using a **Kind** cluster.

The goal was to configure the backend Deployment to scale its number of
Pods automatically based on CPU and memory utilization.

> **Environment:** Local Kubernetes cluster (`kind-zidd4`)\
> **Namespace:** `zidd4`\
> **Target:** `Deployment/backend`

------------------------------------------------------------------------

## 1. What we implemented

-   Installed Kubernetes Metrics Server so the cluster could provide CPU
    and memory metrics.
-   Configured CPU and memory requests and limits for the backend
    container.
-   Created an HPA using the `autoscaling/v2` API.
-   Generated load against the backend Service.
-   Watched HPA increase and decrease the backend replica count.

## 2. Architecture

``` mermaid
flowchart TD
    LG["Temporary Load Generator Pod"]
    SVC["Backend ClusterIP Service"]
    HPA["Horizontal Pod Autoscaler"]
    MS["Metrics Server"]
    DEP["Backend Deployment"]
    P1["Backend Pod"]
    P2["Backend Pod"]
    P3["Additional Backend Pods"]

    LG -->|"HTTP requests"| SVC
    SVC --> DEP
    DEP --> P1
    DEP --> P2
    DEP --> P3
    MS -->|"CPU and memory metrics"| HPA
    HPA -->|"Adjust desired replicas"| DEP
```

**How it works:** Metrics Server provides resource usage metrics. HPA
compares the observed utilization with the configured targets and
adjusts the desired number of backend replicas. The backend Service
distributes requests to the available backend Pods.

## 3. Step-by-step implementation

### Step 1 -- Check the cluster

The existing Kind cluster was reused; it was not recreated.

``` bash
kubectl get nodes
kubectl top nodes
kubectl top pods -n zidd4
```

Initially, `kubectl top` reported that the Metrics API was unavailable
because Metrics Server had not yet been installed.

### Step 2 -- Install Metrics Server

Metrics Server `v0.8.1` was installed. This version is compatible with
the cluster's Kubernetes `v1.33.1`.

``` bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/download/v0.8.1/components.yaml
```

For this local Kind learning cluster, kubelet certificate verification
was disabled for Metrics Server:

``` bash
kubectl patch deployment metrics-server \
  -n kube-system \
  --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

> **Security note:** `--kubelet-insecure-tls` is a local-development
> workaround. Do not use it as a production security configuration.

Wait for the deployment and check the Metrics API:

``` bash
kubectl rollout status deployment/metrics-server -n kube-system
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -n zidd4
```

The Metrics API became available, and `kubectl top` returned resource
usage.

### Step 3 -- Configure backend resource requests and limits

The backend Deployment initially had an empty resource configuration:

``` yaml
resources: {}
```

The following values were added to the backend container in
`k8s/backend-deployment.yaml`:

``` yaml
resources:
  requests:
    cpu: "100m"
    memory: "128Mi"
  limits:
    cpu: "500m"
    memory: "512Mi"
```

Meaning:

  Setting              Value Meaning
  ---------------- --------- ---------------------------------------
  CPU request         `100m` 0.1 CPU core requested for scheduling
  Memory request     `128Mi` 128 MiB requested for scheduling
  CPU limit           `500m` Maximum of 0.5 CPU core
  Memory limit       `512Mi` Maximum of 512 MiB

CPU utilization for an HPA target of `50%` is calculated relative to the
CPU request. With a `100m` request, a 50% target corresponds to an
average of `50m` CPU per Pod.

Apply and verify the Deployment:

``` bash
kubectl apply -f backend-deployment.yaml
kubectl rollout status deployment/backend -n zidd4

kubectl get deployment backend -n zidd4 \
  -o jsonpath='{.spec.template.spec.containers[0].resources}{"\n"}'

kubectl top pods -n zidd4
```

### Step 4 -- Create the HPA manifest

A new file named `k8s/backend-hpa.yaml` was created:

``` yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler

metadata:
  name: backend-hpa
  namespace: zidd4

spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: backend

  minReplicas: 1
  maxReplicas: 5

  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 50

    - type: Resource
      resource:
        name: memory
        target:
          type: Utilization
          averageUtilization: 70

  behavior:
    scaleDown:
      stabilizationWindowSeconds: 60
```

HPA configuration:

  Setting                                  Value
  --------------------------------- ------------
  Target Deployment                    `backend`
  Minimum replicas                             1
  Maximum replicas                             5
  CPU utilization target                     50%
  Memory utilization target                  70%
  Scale-down stabilization window     60 seconds

HPA evaluates both configured metrics. If either metric indicates that
more replicas are needed, it can scale the Deployment up, subject to the
configured maximum.

### Step 5 -- Apply and inspect HPA

``` bash
kubectl apply -f backend-hpa.yaml
kubectl get hpa -n zidd4
kubectl describe hpa backend-hpa -n zidd4
```

The HPA initially reported low CPU and memory utilization, with one
backend replica.

### Step 6 -- Generate load

A temporary BusyBox Pod was created to continuously call the backend
employees API through the Kubernetes Service:

``` bash
kubectl run load-generator \
  --image=busybox:1.36 \
  --restart=Never \
  -n zidd4 \
  -- /bin/sh -c 'while true; do wget -q -O /dev/null http://backend:5000/api/employees; done'
```

In separate terminals, HPA and Pod changes were watched:

``` bash
kubectl get hpa -n zidd4 -w
```

``` bash
kubectl get pods -n zidd4 -w
```

Resource usage could also be observed with:

``` bash
kubectl top pods -n zidd4
```

## 4. HPA test result

The HPA watch output showed the backend scaling from **1 replica to 5
replicas** under load, then scaling down after CPU utilization dropped.

The observed CPU values included:

-   292% against the 50% target
-   386% against the 50% target
-   337% against the 50% target
-   115%, 79%, 80% and 64% during the subsequent observations
-   Later, CPU returned to approximately 1%, and the replica count
    decreased from 5 to 2 and then to 1

The screenshot below is the captured terminal output from the HPA watch
command.

![HPA watch output showing backend replicas scaling up to five and then
scaling down](images/hpa-scaling-watch.webp)

### Result summary

  Test phase               Observed replica count
  ---------------------- ------------------------
  Before load                                   1
  During high CPU load                          5
  After load reduced                            2
  After load settled                            1

**Result:** HPA successfully scaled the backend Deployment up to its
configured maximum of five replicas and later scaled it back down to one
replica.

## 5. Clean up the load generator

After testing, remove the temporary load-generator Pod:

``` bash
kubectl delete pod load-generator -n zidd4
```

The HPA and backend Deployment remain configured. HPA will continue
monitoring metrics and maintain the replica count within the configured
minimum and maximum.

## 6. Useful verification commands

``` bash
# HPA status
kubectl get hpa -n zidd4

# Detailed HPA information and events
kubectl describe hpa backend-hpa -n zidd4

# Backend Deployment
kubectl get deployment backend -n zidd4

# Backend Pods
kubectl get pods -l app=backend -n zidd4

# CPU and memory usage
kubectl top pods -n zidd4

# Metrics Server
kubectl get pods -n kube-system | grep metrics-server
```

## 7. Important distinction: HPA vs Cluster Autoscaler

-   **HPA** changes the number of application Pods in a Deployment.
-   **Cluster Autoscaler** changes the number of Kubernetes worker nodes
    when additional node capacity is needed or nodes are underutilized.

This project demonstrates HPA on Kind. Kind does not provide a cloud
node group that Cluster Autoscaler can use to provision real cloud
worker nodes. Cluster Autoscaler behaviour can be studied or simulated
locally, but real automatic cloud-node provisioning requires supported
infrastructure and a node-group provider.

------------------------------------------------------------------------

## Conclusion

Horizontal Pod Autoscaling was successfully implemented and tested
locally on Kind. Metrics Server supplied resource metrics, the backend
Deployment was configured with resource requests and limits, and HPA
automatically adjusted backend replicas in response to CPU and memory
utilization.

**Project:**
[k8s-EMS-project](https://github.com/ddas2707/k8s-EMS-project)
