#!/usr/bin/env bash
set -euo pipefail
echo "WARNING: deleting kind cluster zidd4 removes all Kubernetes workloads and in-cluster data."
read -r -p "Type zidd4 exactly to delete this cluster: " answer
[[ "$answer" == "zidd4" ]] || { echo "Cancelled."; exit 1; }
kind delete cluster --name zidd4
