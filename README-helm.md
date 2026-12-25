# Kubernetes Helm Deployment – Zidd4 Project

## Overview

This document covers the Helm Chart implementation for the Zidd4 Employee Management Application.

The objective is to deploy the same application into separate environments using Helm with environment-specific configuration.

### Project Structure

```text
zidd4-proj1/
├── helm/
│   └── demo-app/
│       ├── Chart.yaml
│       ├── values.yaml
│       ├── values-prod.yaml
│       └── templates/
│           ├── backend-deployment.yaml
│           ├── backend-service.yaml
│           ├── backend-hpa.yaml
│           ├── frontend-deployment.yaml
│           ├── frontend-service.yaml
│           ├── frontend-ingress.yaml
│           ├── postgres-statefulset.yaml
│           ├── postgres-service.yaml
│           ├── postgres-pvc.yaml
│           └── postgres-secret.yaml
```

## 1. Helm Chart Configuration

Created a Helm Chart named `demo-app`.

- `Chart.yaml` – Chart metadata.
- `values.yaml` – Default application configuration.
- `values-prod.yaml` – Production-specific configuration.
- `templates/` – Kubernetes resource templates.

The chart includes:

- Backend Deployment and Service
- Frontend Deployment and Service
- PostgreSQL StatefulSet and Service
- PostgreSQL PersistentVolumeClaim
- PostgreSQL Secret
- Backend Horizontal Pod Autoscaler
- Frontend Ingress

## 2. Validate Helm Chart

Command:

```bash
helm lint ./helm/demo-app
```

Result:

```text
1 chart(s) linted, 0 chart(s) failed
```

## 3. Render Helm Templates

Before installing the application, rendered the Kubernetes manifests:

```bash
helm template demo-dev ./helm/demo-app -n dev
```

This checks the generated Kubernetes YAML without deploying resources.

## 4. Verify StorageClass

Checked the available Kubernetes StorageClass:

```bash
kubectl get storageclass
```

Result:

```text
NAME                 PROVISIONER
standard (default)   rancher.io/local-path
```

The `standard` StorageClass is used for PostgreSQL persistent storage.

## 5. Deploy DEV Environment

Installed the Helm release in the `dev1` namespace.

Command:

```bash
helm install demo-dev ./helm/demo-app -n dev1 --create-namespace
```

Deployment result:

```text
NAME: demo-dev
NAMESPACE: dev1
STATUS: deployed
REVISION: 1
```

## 6. Verify DEV Deployment

Check all Kubernetes resources:

```bash
kubectl get all -n dev1
```

Observed resources:

| Component | Replicas | Status |
|---|---:|---|
| Backend | 1 | Running |
| Frontend | 2 | Running |
| PostgreSQL | 1 | Running |

Check PostgreSQL PVC:

```bash
kubectl get pvc -n dev1
```

Result:

```text
NAME          STATUS   CAPACITY   STORAGECLASS
postgres-pvc  Bound    4Gi        standard
```

The PostgreSQL PVC was successfully bound.

## 7. Upgrade DEV Release

Upgraded the backend Deployment from 1 to 3 replicas using Helm.

Command:

```bash
helm upgrade demo-dev ./helm/demo-app -n dev1 --set backend.replicas=3
```

Upgrade result:

```text
NAME: demo-dev
NAMESPACE: dev1
STATUS: deployed
REVISION: 2
DESCRIPTION: Upgrade complete
```

### Screenshot – Helm Upgrade

![Helm upgrade showing revision 2, backend replica update and Helm history](screenshots/helm-upgrade-dev.webp)

Verify the Deployment:

```bash
kubectl get deployments -n dev1
```

At the time of the screenshot, the backend showed `1/3` ready replicas, indicating that the rollout was still in progress.

## 8. Check Helm Release History

Command:

```bash
helm history demo-dev -n dev1
```

Observed history:

| Revision | Status | Description |
|---|---|---|
| 1 | superseded | Install complete |
| 2 | deployed | Upgrade complete |

This displays the release revisions and their deployment status.

## 9. Test Failed Upgrade

Intentionally use an invalid backend image tag to simulate a deployment failure.

```bash
helm upgrade demo-dev ./helm/demo-app -n dev1 \
  --set backend.replicas=3 \
  --set backend.image.tag=does-not-exist
```

Check the deployment:

```bash
kubectl get pods -n dev1
```

Check Helm history:

```bash
helm history demo-dev -n dev1
```

## 10. Rollback Helm Release

Identify the last successful revision:

```bash
helm history demo-dev -n dev1
```

Rollback to the previous successful revision (replace `REVISION` with its actual revision number):

```bash
helm rollback demo-dev REVISION -n dev1
```

Verify the application:

```bash
kubectl get pods -n dev1
kubectl get deployments -n dev1
```

## 11. Useful Helm Commands

List Helm releases:

```bash
helm list -A
```

Get release values:

```bash
helm get values demo-dev -n dev1
```

Get release details:

```bash
helm status demo-dev -n dev1
```

Uninstall DEV release:

```bash
helm uninstall demo-dev -n dev1
```

Uninstall PROD release:

```bash
helm uninstall demo-prod -n prod1
```

---

## Current Progress

- [x] Helm Chart created.
- [x] Kubernetes templates configured.
- [x] Helm lint passed.
- [x] DEV release installed successfully.
- [x] Backend, frontend and PostgreSQL verified.
- [x] PostgreSQL PVC successfully bound.
- [x] Backend upgrade command executed (revision 2).
- [x] Verify all 3 backend replicas become ready.
- [x] Test failed upgrade using invalid image tag.
- [x] Rollback to the last successful revision.
- [x] Complete production deployment and verification.
- [x] Uninstall both releases.
