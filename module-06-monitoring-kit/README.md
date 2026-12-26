# Module 06 — Kubernetes Monitoring (kind + Helm)

Repeatable, modular setup for the local `kind-zidd4` cluster.

## What this kit does

- Creates the 3-node kind cluster only when it does not already exist.
- Checks Docker, kind, kubectl, Helm, cluster context, and node readiness.
- Installs `kube-prometheus-stack` with Helm chart version `92.2.0`.
- Deploys the demo nginx and CPU-stress workloads in namespace `demo`.
- Applies a PrometheusRule for high CPU usage.
- Provides status, Grafana access, and cleanup scripts.

**Safety:** Normal setup scripts never delete the cluster. Cluster deletion is a separate, explicitly confirmed operation. Deleting a kind cluster deletes its Kubernetes workloads and in-cluster persistent data. Back up anything important first.

## Requirements

- Docker Desktop running
- `kind`
- `kubectl`
- Helm 3
- macOS/Linux shell

## Directory layout

```text
module-06-monitoring-kit/
├── kind-config.yaml
├── README.md
├── scripts/
│   ├── 00-prereq-check.sh
│   ├── 01-create-cluster.sh
│   ├── 02-install-monitoring.sh
│   ├── 03-status.sh
│   ├── 04-grafana.sh
│   ├── 05-deploy-demo.sh
│   ├── 06-apply-alert.sh
│   ├── 07-cleanup-demo.sh
│   ├── 08-uninstall-monitoring.sh
│   └── 99-delete-cluster.sh
└── manifests/
    └── demo-apps.yaml
```

## First-time setup

From this directory:

```bash
chmod +x scripts/*.sh
./scripts/00-prereq-check.sh
./scripts/01-create-cluster.sh
./scripts/02-install-monitoring.sh
./scripts/03-status.sh
```

If the cluster already exists and is healthy, skip `01-create-cluster.sh`.

## Grafana

```bash
./scripts/04-grafana.sh
```

Open http://localhost:3000 and sign in as `admin`. The script prints the password from the Kubernetes Secret and starts a foreground port-forward. Press Ctrl+C to stop the port-forward.

## Demo workloads and alert

```bash
./scripts/05-deploy-demo.sh
./scripts/06-apply-alert.sh
```

The demo manifest creates two nginx replicas and a CPU stress deployment with CPU limit `250m` and memory limit `200Mi`.

The PrometheusRule expression is based on the Module 06 CPU usage / CPU limit query. Check that Prometheus is selecting the rule and that the required metrics exist before testing the alert.

## Cleanup

Remove only the demo workloads:

```bash
./scripts/07-cleanup-demo.sh
```

Uninstall the monitoring release and namespace:

```bash
./scripts/08-uninstall-monitoring.sh
```

This does not delete CRDs by default. CRDs are cluster-scoped and may be shared by other releases. Review them separately before removing any.

Delete the entire kind cluster only when you intentionally want a fresh cluster:

```bash
./scripts/99-delete-cluster.sh
```

The script asks you to type the cluster name exactly.

## Discord / Grafana notification setup

The Discord webhook is intentionally not embedded in this kit. Never commit a webhook URL to Git. Create the Grafana contact point and notification policy through Grafana's Alerting UI, using your own webhook URL. The alert rule in `manifests/high-cpu-prometheusrule.yaml` creates a Kubernetes PrometheusRule; it does not configure a Discord contact point.

## Re-running safely

- `01-create-cluster.sh`: exits without changing an existing cluster.
- `02-install-monitoring.sh`: uses `helm upgrade --install`, so it is safe to rerun.
- `05-deploy-demo.sh`: uses `kubectl apply`, so it is safe to rerun.
- `06-apply-alert.sh`: uses `kubectl apply`, so it is safe to rerun.
