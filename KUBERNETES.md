# ☸️ Deploying JurisAI on Kubernetes

This guide covers deploying the full **JurisAI** multi-agent legal reasoning and observability platform onto any Kubernetes cluster (Local **kind** / **Minikube** / **Docker Desktop K8s**, or Cloud **EKS**, **GKE**, and **AKS**).

---

## 🏗️ Architecture Overview

```
                            +-----------------------------------+
                            |         Kubernetes Ingress        |
                            +-----------------+-----------------+
                                              |
                +-----------------------------+-----------------------------+
                |                             |                             |
                v                             v                             v
        +---------------+             +---------------+             +---------------+
        |   Frontend    |             |    Backend    |             |    Grafana    |
        | (React/Nginx) |             |   (FastAPI)   |             | (Port 3000)   |
        |  Port 80/8080 |             |  Port 8000    |             +-------+-------+
        +-------+-------+             +-------+-------+                     |
                |                             |                             |
                |                             | Scrapes /metrics            |
                |                             v                             v
                |                      +---------------+             +---------------+
                +--------------------->|  ChromaDB /   |             |  Prometheus   |
                   Internal Service    |  Ollama Pod   |             | (Port 9090)   |
                                       +---------------+             +---------------+
```

---

## 📁 Kubernetes Manifest Structure (`k8s/`)

| File | Resource | Description |
| :--- | :--- | :--- |
| `00-namespace.yaml` | `Namespace` | Creates isolated `jurisai` namespace |
| `01-configmap.yaml` | `ConfigMap` | Backend configuration & environment variables |
| `02-pvc.yaml` | `PersistentVolumeClaim` | 4 persistent storage claims (ChromaDB, Ollama, Prometheus, Grafana) |
| `03-ollama.yaml` | `Deployment`, `Service` | Ollama LLM container with auto-download hook for `qwen2.5:0.5b` |
| `04-backend.yaml` | `Deployment`, `Service` | 8-Agent FastAPI backend with Liveness & Readiness probes |
| `05-prometheus.yaml` | `ConfigMap`, `Deployment`, `Service` | Prometheus scraping `jurisai-backend:8000/metrics` |
| `06-grafana.yaml` | `ConfigMap`, `Deployment`, `Service` | Visual observability dashboards with embedding enabled |
| `07-frontend.yaml` | `ConfigMap`, `Deployment`, `Service` | React/Vite single-page app with Nginx reverse proxy |
| `08-ingress.yaml` | `Ingress` | Optional unified HTTP ingress routing |
| `kind-config.yaml` | `Cluster` | Local kind cluster configuration with host port mappings |
| `deploy.sh` | Bash script | 1-click automated build, image sideload, and deployment |
| `undeploy.sh` | Bash script | Clean cluster teardown script |

---

## 🚀 Quickstart: Deploy Locally with 1 Command

Ensure Docker is running, then execute:

```bash
./k8s/deploy.sh
```

The script will automatically:
1. Detect or create a local `kind` Kubernetes cluster (`jurisai-cluster`).
2. Build the `jurisai-backend` and `jurisai-frontend` Docker images.
3. Sideload images directly into the Kubernetes nodes.
4. Apply all manifests in dependency order.
5. Wait for rollouts and healthchecks to pass.

---

## 🌐 Accessing the Services

Once deployed, access your services via either **Host Ports** or **kubectl port-forward**:

### Option A: Direct Host Ports (via kind NodePort mapping)
- **Frontend UI**: [http://localhost:8080](http://localhost:8080)
- **FastAPI Swagger Docs**: [http://localhost:8001/docs](http://localhost:8001/docs)
- **Grafana Observability**: [http://localhost:3001](http://localhost:3001)
- **Prometheus Targets**: [http://localhost:9091/targets](http://localhost:9091/targets)

### Option B: Standard Kubernetes Port-Forwarding
```bash
# Frontend UI
kubectl port-forward svc/jurisai-frontend 5173:80 -n jurisai

# Backend API
kubectl port-forward svc/jurisai-backend 8000:8000 -n jurisai

# Grafana Dashboard
kubectl port-forward svc/jurisai-grafana 3000:3000 -n jurisai

# Prometheus Server
kubectl port-forward svc/jurisai-prometheus 9090:9090 -n jurisai
```

---

## ☁️ Deploying to Cloud Kubernetes (AWS EKS / Google GKE / Azure AKS)

1. **Tag and Push Docker Images to Your Registry (e.g. ECR, GCR, Docker Hub)**:
   ```bash
   docker tag jurisai-backend:latest <your-registry>/jurisai-backend:latest
   docker tag jurisai-frontend:latest <your-registry>/jurisai-frontend:latest

   docker push <your-registry>/jurisai-backend:latest
   docker push <your-registry>/jurisai-frontend:latest
   ```

2. **Update Image Paths in Manifests**:
   In `k8s/04-backend.yaml` and `k8s/07-frontend.yaml`, replace `image: jurisai-backend:latest` with `<your-registry>/jurisai-backend:latest`.

3. **Apply to Cloud Cluster**:
   ```bash
   kubectl apply -f k8s/00-namespace.yaml
   kubectl apply -f k8s/01-configmap.yaml
   kubectl apply -f k8s/02-pvc.yaml
   kubectl apply -f k8s/03-ollama.yaml
   kubectl apply -f k8s/04-backend.yaml
   kubectl apply -f k8s/05-prometheus.yaml
   kubectl apply -f k8s/06-grafana.yaml
   kubectl apply -f k8s/07-frontend.yaml
   kubectl apply -f k8s/08-ingress.yaml
   ```

4. **Change Service Type to LoadBalancer**:
   For cloud public access, change `type: NodePort` in `k8s/07-frontend.yaml` to `type: LoadBalancer`. Cloud providers will automatically provision a Cloud Load Balancer (AWS ALB/ELB, GCP Cloud Load Balancer, Azure App Gateway).

---

## 🔍 Verification & Troubleshooting Commands

```bash
# Check all running pods
kubectl get pods -n jurisai

# View live backend logs
kubectl logs -f deployment/jurisai-backend -n jurisai

# View Ollama model download progress
kubectl logs -f deployment/jurisai-ollama -n jurisai

# Test backend health check from within cluster
kubectl run curl-test --rm -i --tty --image=curlimages/curl -n jurisai -- curl -s http://jurisai-backend:8000/api/health
```

---

## 🧹 Teardown

To delete all JurisAI resources from the cluster:
```bash
./k8s/undeploy.sh
```
