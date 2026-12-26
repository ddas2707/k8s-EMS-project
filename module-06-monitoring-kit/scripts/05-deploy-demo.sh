#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
kubectl config use-context kind-zidd4
kubectl apply -f "$ROOT/manifests/demo-apps.yaml"
kubectl -n demo rollout status deployment/nginx-web --timeout=180s
kubectl -n demo get pods -o wide
