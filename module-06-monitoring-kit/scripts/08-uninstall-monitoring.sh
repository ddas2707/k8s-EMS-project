#!/usr/bin/env bash
set -euo pipefail
echo "This removes Helm release kps and namespace monitoring."
read -r -p "Type uninstall-kps to continue: " answer
[[ "$answer" == "uninstall-kps" ]] || { echo "Cancelled."; exit 1; }
helm uninstall kps --namespace monitoring || true
kubectl delete namespace monitoring --ignore-not-found
echo "Monitoring namespace removal requested. CRDs were not deleted."
