#!/usr/bin/env bash
set -euo pipefail
kubectl delete namespace demo --ignore-not-found
