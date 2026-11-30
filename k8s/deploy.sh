#!/usr/bin/env bash
# ==============================================================================
# JurisAI Kubernetes Automated Deployment Script
# Multi-Agent Constraint-Aware Legal Reasoning & Observability Platform
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "=== [1/6] Verifying Kubernetes Environment ==="
CLUSTER_NAME="jurisai-cluster"

if ! kubectl cluster-info >/dev/null 2>&1; then
    echo "No active Kubernetes cluster found. Checking for kind..."
    if command -v kind >/dev/null 2>&1; then
        echo "Creating local kind Kubernetes cluster '${CLUSTER_NAME}'..."
        kind create cluster --config "${SCRIPT_DIR}/kind-config.yaml"
    else
        echo "Error: kubectl cannot connect to a cluster and kind is not installed."
        echo "Please start Docker Desktop Kubernetes, Minikube, or install kind."
        exit 1
    fi
else
    echo "Connected to active Kubernetes cluster:"
    kubectl cluster-info | head -n 2
fi

echo ""
echo "=== [2/6] Building Local Docker Images ==="
echo "Building backend image: jurisai-backend:latest..."
docker build -t jurisai-backend:latest -f "${ROOT_DIR}/Dockerfile" "${ROOT_DIR}"

echo "Building frontend image: jurisai-frontend:latest..."
docker build -t jurisai-frontend:latest -f "${ROOT_DIR}/frontend/Dockerfile" "${ROOT_DIR}/frontend"

# If running on kind, load images directly into the cluster nodes
CURRENT_CONTEXT="$(kubectl config current-context 2>/dev/null || true)"
if [[ "${CURRENT_CONTEXT}" == *"kind"* ]]; then
    echo "Kind cluster detected. Loading Docker images into nodes..."
    kind load docker-image jurisai-backend:latest --name "${CLUSTER_NAME}" || true
    kind load docker-image jurisai-frontend:latest --name "${CLUSTER_NAME}" || true
fi

echo ""
echo "=== [3/6] Applying Kubernetes Manifests ==="
kubectl apply -f "${SCRIPT_DIR}/00-namespace.yaml"
kubectl apply -f "${SCRIPT_DIR}/01-configmap.yaml"
kubectl apply -f "${SCRIPT_DIR}/02-pvc.yaml"
kubectl apply -f "${SCRIPT_DIR}/03-ollama.yaml"
kubectl apply -f "${SCRIPT_DIR}/04-backend.yaml"
kubectl apply -f "${SCRIPT_DIR}/05-prometheus.yaml"
kubectl apply -f "${SCRIPT_DIR}/06-grafana.yaml"
kubectl apply -f "${SCRIPT_DIR}/07-frontend.yaml"
kubectl apply -f "${SCRIPT_DIR}/08-ingress.yaml"

echo ""
echo "=== [4/6] Waiting for Deployments to Roll Out ==="
echo "Waiting for backend..."
kubectl rollout status deployment/jurisai-backend -n jurisai --timeout=180s

echo "Waiting for frontend..."
kubectl rollout status deployment/jurisai-frontend -n jurisai --timeout=120s

echo "Waiting for prometheus..."
kubectl rollout status deployment/jurisai-prometheus -n jurisai --timeout=120s

echo "Waiting for grafana..."
kubectl rollout status deployment/jurisai-grafana -n jurisai --timeout=120s

echo "Waiting for ollama..."
kubectl rollout status deployment/jurisai-ollama -n jurisai --timeout=180s

echo "Downloading Ollama LLM model inside cluster..."
kubectl exec -i deployment/jurisai-ollama -n jurisai -- ollama pull qwen2.5:0.5b

echo ""
echo "=== [5/6] Cluster Pod Status ==="
kubectl get pods -n jurisai -o wide
echo ""
kubectl get svc -n jurisai

echo ""
echo "========================================================================"
echo "🎉 JurisAI Successfully Deployed on Kubernetes!"
echo "========================================================================"
echo "Access via NodePorts (or kind extraPortMappings):"
echo "  • Frontend Web UI:    http://localhost:8080 (NodePort: 30080)"
echo "  • Backend Swagger:    http://localhost:8001/docs (NodePort: 30800)"
echo "  • Grafana Dashboard:  http://localhost:3001 (NodePort: 30030)"
echo "  • Prometheus Targets: http://localhost:9091 (NodePort: 30090)"
echo ""
echo "Or use standard port-forwarding:"
echo "  kubectl port-forward svc/jurisai-frontend 5173:80 -n jurisai"
echo "  kubectl port-forward svc/jurisai-backend 8000:8000 -n jurisai"
echo "  kubectl port-forward svc/jurisai-grafana 3000:3000 -n jurisai"
echo "  kubectl port-forward svc/jurisai-prometheus 9090:9090 -n jurisai"
echo "========================================================================"
