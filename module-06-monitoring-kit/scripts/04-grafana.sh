#!/usr/bin/env bash
set -euo pipefail
kubectl config use-context kind-zidd4
kubectl -n monitoring get secret kps-grafana >/dev/null
echo "Grafana username: admin"
printf "Grafana password: "
kubectl -n monitoring get secret kps-grafana -o jsonpath='{.data.admin-password}' | base64 --decode
echo
echo "Opening Grafana at http://localhost:3000 (Ctrl+C stops port-forward)."
kubectl -n monitoring port-forward svc/kps-grafana 3000:80
