#!/usr/bin/env bash
set -euo pipefail
for cmd in docker kind kubectl helm; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Missing required command: $cmd"; exit 1; }
done
docker info >/dev/null
echo "Docker is reachable."
echo "kind: $(kind version)"
helm version --short
echo
if kind get clusters | grep -qx zidd4; then
  kubectl config use-context kind-zidd4
  kubectl get nodes -o wide
else
  echo "Cluster kind-zidd4 does not exist yet. Run scripts/01-create-cluster.sh."
fi
