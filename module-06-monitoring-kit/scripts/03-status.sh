#!/usr/bin/env bash
set -euo pipefail
kubectl config use-context kind-zidd4
echo "=== Nodes ==="
kubectl get nodes -o wide
echo
echo "=== Monitoring pods ==="
kubectl get pods -n monitoring -o wide
echo
echo "=== Demo pods (if deployed) ==="
kubectl get pods -n demo -o wide 2>/dev/null || true
echo
echo "=== Helm releases ==="
helm list -A
