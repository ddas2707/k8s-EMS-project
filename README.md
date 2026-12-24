# Employee Management System – Docker & Kubernetes Deployment

A containerized Employee Management System deployed using **Docker, Docker Compose, Kubernetes (Kind), and NGINX Ingress Controller**.

This project demonstrates how to containerize a full-stack application, deploy it on Kubernetes, configure persistent database storage, expose services internally, and route external HTTP traffic through an Ingress Controller.

---

## Project Overview

The Employee Management System is a simple full-stack application that allows users to:

- Add employees.
- View employee records.
- Delete employee records.
- Store employee information in PostgreSQL.

The application consists of three main components:

| Component | Technology | Purpose |
|---|---|---|
| Frontend | HTML, CSS, JavaScript, NGINX | User interface |
| Backend | Python, Flask | REST API |
| Database | PostgreSQL 17 | Persistent employee data |

---

## Technology Stack

- **Containerization:** Docker
- **Container Orchestration:** Kubernetes
- **Local Kubernetes Cluster:** Kind
- **Application Deployment:** Kubernetes Deployments and StatefulSets
- **Database Storage:** PersistentVolumeClaim (PVC)
- **Networking:** Kubernetes ClusterIP Services
- **Ingress:** F5 NGINX Ingress Controller
- **Package Management:** Helm
- **Version Control:** Git and GitHub

---

## Architecture

### High-Level Application Architecture

```mermaid
flowchart TB
    U["User / Web Browser"]
    I["NGINX Ingress Controller"]
    FS["Frontend ClusterIP Service"]
    F1["Frontend Pod 1"]
    F2["Frontend Pod 2"]
    BS["Backend ClusterIP Service"]
    B["Flask Backend Pod"]
    PS["PostgreSQL ClusterIP Service"]
    DB["PostgreSQL StatefulSet Pod"]
    PVC[("Persistent Volume Claim")]

    U -->|"HTTP"| I
    I -->|"Host: zidd4.local / Path: /"| FS
    FS --> F1
    FS --> F2
    F1 -->|"REST API /api/"| BS
    F2 -->|"REST API /api/"| BS
    BS --> B
    B -->|"SQL queries"| PS
    PS --> DB
    DB --> PVC
```

### Kubernetes Cluster Architecture

```mermaid
flowchart TB
    subgraph KIND["Kind Kubernetes Cluster – zidd4"]
        CP["Control Plane"]
        W1["Worker Node 1"]
        W2["Worker Node 2"]

        subgraph APP["Namespace: zidd4"]
            ING["Ingress Resource"]
            FRONT["Frontend Deployment – 2 Replicas"]
            BACK["Backend Deployment – 1 Replica"]
            PG["PostgreSQL StatefulSet – 1 Replica"]
            SEC["PostgreSQL Secret"]
            STORE[("PostgreSQL PVC – 4Gi")]

            ING --> FRONT
            FRONT --> BACK
            BACK --> PG
            SEC -.-> PG
            SEC -.-> BACK
            PG --> STORE
        end

        subgraph INGRESS["Namespace: nginx-ingress"]
            CTRL["NGINX Ingress Controller"]
        end

        CTRL --> ING
    end
```

### Request Flow

1. A user accesses the application through the browser.
2. The NGINX Ingress Controller receives the HTTP request.
3. The Ingress resource matches the hostname `zidd4.local`.
4. Traffic is forwarded to the frontend Kubernetes Service.
5. The frontend NGINX server serves the application.
6. API requests under `/api/` are proxied to the backend Service.
7. The Flask backend communicates with PostgreSQL.
8. Employee records are stored in persistent database storage.

---

## Project Structure

```text
zidd4-proj1/
│
├── backend/
│   ├── app.py
│   ├── Dockerfile
│   └── requirements.txt
│
├── frontend/
│   ├── index.html
│   ├── script.js
│   ├── style.css
│   ├── nginx.conf
│   └── Dockerfile
│
├── k8s/
│   ├── postgres-secret.yaml
│   ├── postgres-pvc.yaml
│   ├── postgres-statefulset.yaml
│   ├── postgres-service.yaml
│   ├── backend-deployment.yaml
│   ├── backend-service.yaml
│   ├── frontend-deployment.yaml
│   ├── frontend-service.yaml
│   └── frontend-ingress.yaml
│
├── docker-compose.yml
├── kind-config.yaml
├── .env
└── README.md
```

**Note:** Sensitive files such as `.env` and `postgres-secret.yaml` should not be committed to GitHub. The listed files describe the local project structure; secret manifests should be created separately during deployment.

---

## Running the Application with Docker Compose

### Prerequisites

- Docker installed
- Docker Compose available

### Start the application

```bash
docker compose up -d --build
```

### Check running containers

```bash
docker compose ps
```

### View logs

```bash
docker compose logs -f
```

### Access the application

```text
http://localhost:8080
```

### Stop the application

```bash
docker compose down
```

---

## Kubernetes Deployment Using Kind

### 1. Create the Kind cluster

```bash
kind create cluster --config kind-config.yaml
```

Verify the nodes:

```bash
kubectl get nodes
```

### 2. Create the application namespace

```bash
kubectl create namespace zidd4
```

### 3. Create database credentials

Create the PostgreSQL Secret using your own credentials. Do not commit the actual Secret file to GitHub.

```bash
kubectl apply -f k8s/postgres-secret.yaml
```

### 4. Deploy PostgreSQL

```bash
kubectl apply -f k8s/postgres-pvc.yaml
kubectl apply -f k8s/postgres-statefulset.yaml
kubectl apply -f k8s/postgres-service.yaml
```

Verify:

```bash
kubectl get pods -n zidd4
kubectl get pvc -n zidd4
kubectl get svc -n zidd4
```

### 5. Deploy the backend

```bash
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml
```

Verify:

```bash
kubectl get pods -n zidd4
kubectl logs deployment/backend -n zidd4
```

### 6. Deploy the frontend

```bash
kubectl apply -f k8s/frontend-deployment.yaml
kubectl apply -f k8s/frontend-service.yaml
```

Verify:

```bash
kubectl get pods -n zidd4
kubectl get svc -n zidd4
```

### 7. Install NGINX Ingress Controller using Helm

Add the Helm repository:

```bash
helm repo add nginx-stable https://helm.nginx.com/stable
helm repo update
```

Install the controller:

```bash
helm install nginx-ingress nginx-stable/nginx-ingress \
  --namespace nginx-ingress \
  --create-namespace \
  --set controller.service.type=NodePort \
  --set controller.service.httpPort.nodePort=30080 \
  --set controller.service.httpsPort.nodePort=30443
```

Verify:

```bash
kubectl get pods -n nginx-ingress
kubectl get svc -n nginx-ingress
kubectl get ingressclass
```

### 8. Configure Ingress

Apply the frontend Ingress resource:

```bash
kubectl apply -f k8s/frontend-ingress.yaml
```

Verify:

```bash
kubectl get ingress -n zidd4
kubectl describe ingress frontend-ingress -n zidd4
```

### 9. Access the application locally

For the current Kind setup, forward the NGINX Ingress Service to your local machine:

```bash
kubectl port-forward svc/nginx-ingress-controller 8080:80 -n nginx-ingress
```

Add the following entry to your Mac's `/etc/hosts` file:

```text
127.0.0.1 zidd4.local
```

Open the application:

```text
http://zidd4.local:8080
```

---

## Application Verification

### Check Kubernetes resources

```bash
kubectl get pods -n zidd4
kubectl get services -n zidd4
kubectl get ingress -n zidd4
kubectl get pvc -n zidd4
```

### Test backend health

```bash
curl -H "Host: zidd4.local" \
http://localhost:8080/api/health
```

Expected response:

```json
{
  "status": "Backend is running"
}
```

### Retrieve employee records

```bash
curl -H "Host: zidd4.local" \
http://localhost:8080/api/employees
```

### Verify database records

```bash
kubectl exec -it postgres-0 -n zidd4 -- \
psql -U postgres -d postgres
```

Inside PostgreSQL:

```sql
SELECT * FROM employees;
```

---

## Kubernetes Resources Used

| Kubernetes Resource | Purpose |
|---|---|
| Namespace | Isolates application resources |
| Secret | Stores database credentials |
| PersistentVolumeClaim | Requests persistent database storage |
| StatefulSet | Manages PostgreSQL |
| Deployment | Manages frontend and backend Pods |
| ClusterIP Service | Enables internal service communication |
| Ingress | Defines external HTTP routing |
| NGINX Ingress Controller | Handles incoming HTTP traffic |

---

## Key Concepts Demonstrated

- Docker image building and containerization.
- Multi-container application deployment.
- Docker Compose orchestration.
- Kubernetes cluster creation using Kind.
- Kubernetes Deployments and StatefulSets.
- Persistent storage using PVC.
- Kubernetes Secrets and environment variables.
- Service discovery and internal networking.
- Ingress-based HTTP routing.
- Helm-based controller installation.
- Application health checks and API verification.

---

## Future Improvements

- Implement Horizontal Pod Autoscaling (HPA).
- Configure resource requests and limits.
- Explore cluster autoscaling concepts.
- Package application resources using Helm charts.
- Add monitoring using Prometheus and Grafana.
- Implement CI/CD using GitHub Actions.
- Configure HTTPS and TLS certificates.
- Improve Secret management and deployment security.

---

## Repository

**GitHub:** https://github.com/ddas2707/k8s-EMS-project

---

*Built as a hands-on DevOps learning project to understand containerization, Kubernetes orchestration, networking, persistent storage, and application deployment.*
