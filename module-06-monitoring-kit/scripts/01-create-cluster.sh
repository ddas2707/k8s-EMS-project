#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if kind get clusters | grep -qx zidd4; then
  echo "Cluster zidd4 already exists; leaving it untouched."
  kubectl config use-context kind-zidd4
else
  kind create cluster --config "$ROOT/kind-config.yaml"
fi
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl get nodes -o wide
