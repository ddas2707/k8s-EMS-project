#!/usr/bin/env bash
set -euo pipefail
kubectl config use-context kind-zidd4
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --version 92.2.0 \
  --wait \
  --timeout 10m
kubectl -n monitoring get pods -o wide
