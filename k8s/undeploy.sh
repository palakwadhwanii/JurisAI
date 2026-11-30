#!/usr/bin/env bash
# ==============================================================================
# JurisAI Kubernetes Teardown Script
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Deleting JurisAI Kubernetes resources..."
kubectl delete namespace jurisai --ignore-not-found=true

read -p "Do you also want to delete the local kind cluster 'jurisai-cluster'? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    if command -v kind >/dev/null 2>&1; then
        kind delete cluster --name jurisai-cluster || true
    fi
fi

echo "Teardown complete."
