# Kubernetes Monitoring with Prometheus and Grafana

A beginner-friendly guide to setting up monitoring on a local Kubernetes `kind` cluster, viewing CPU and memory usage, and configuring email alerts.

## 1. What are we building?

- **Prometheus** collects and stores metrics such as CPU and memory usage.
- **Grafana** displays metrics in dashboards and evaluates alert rules.
- **Alertmanager** handles notifications for Prometheus alerting rules.
- **Node Exporter** collects node-level metrics.
- **kube-state-metrics** exposes information about Kubernetes objects such as pods and deployments.

```text
Kubernetes pods and nodes
          |
          v
     Prometheus
  (collects metrics)
          |
          v
       Grafana
 (dashboards and alerts)
          |
          v
   Email notification
```

## 2. Prerequisites

This walkthrough assumes Docker, `kind`, `kubectl`, and Helm are installed, and a kind cluster named `zidd4` exists.

Check the current context and nodes:

```bash
kubectl config current-context
kubectl get nodes
```

The context should be `kind-zidd4`, and the nodes should be `Ready`.

> **Namespaces used:** monitoring tools run in `monitoring`; the demo applications run in `demo`. The separate application in `dev1` is not part of this demo.

## 3. Install the monitoring stack

Add the Prometheus Community Helm repository:

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

Install `kube-prometheus-stack` version `92.2.0`:

```bash
helm install kps prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --version 92.2.0
```

This installs Prometheus, Grafana, Alertmanager, Node Exporter, kube-state-metrics, and the Prometheus Operator.

Check the pods:

```bash
kubectl get pods -n monitoring
```

Wait until the pods are `Running` and their containers are ready.

### Access Grafana

Run this command and keep the terminal open:

```bash
kubectl port-forward -n monitoring svc/kps-grafana 3000:80
```

Open http://localhost:3000.

Login:

- Username: `admin`
- Password:

```bash
kubectl get secret kps-grafana -n monitoring \
  -o jsonpath="{.data.admin-password}" | base64 -d
echo
```

### Access Prometheus

In a second terminal, run:

```bash
kubectl port-forward -n monitoring \
  svc/kps-kube-prometheus-stack-prometheus 9090:9090
```

Keep the terminal open and visit http://localhost:9090. Prometheus provides a query page for running PromQL expressions directly.

## 4. Deploy demo applications

Create a namespace:

```bash
kubectl create namespace demo
```

Create `demo-apps.yaml` with this content:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-web
  namespace: demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: nginx-web
  template:
    metadata:
      labels:
        app: nginx-web
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
          ports:
            - containerPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cpu-stress
  namespace: demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cpu-stress
  template:
    metadata:
      labels:
        app: cpu-stress
    spec:
      containers:
        - name: stress
          image: polinux/stress
          command: ["stress"]
          args: ["--cpu", "1", "--timeout", "3600"]
          resources:
            requests:
              cpu: 100m
              memory: 64Mi
            limits:
              cpu: 250m
              memory: 200Mi
```

Apply and verify:

```bash
kubectl apply -f demo-apps.yaml
kubectl get pods -n demo -o wide
```

Expected: two `nginx-web` pods and one `cpu-stress` pod, all `Running` and ready.

### Why does the stress container specify `command`?

The `polinux/stress` image needs the `stress` executable to run. The `args` are options passed to that executable. Without `command`, Kubernetes may try to execute `--cpu` as the command and the container can fail with:

```text
exec: "--cpu": executable file not found in $PATH
```

This is why the manifest specifies:

```yaml
command: ["stress"]
args: ["--cpu", "1", "--timeout", "3600"]
```

The CPU limit is `250m` (one quarter of a CPU core), so the container should approach that limit while the stress process runs.

## 5. View CPU and memory metrics in Grafana

In Grafana:

1. Open **Dashboards**.
2. Select **Kubernetes / Compute Resources / Namespace (Pods)**.
3. Set the time range to **Last 15 minutes**.
4. Set the `namespace` dropdown to `demo`.

You should see CPU and memory metrics for the demo pods. The `cpu-stress` pod is designed to consume CPU; the idle Nginx pods may show very low CPU usage.

### Understand requests, limits, and utilisation

For the stress pod:

| Resource | Request | Limit |
|---|---:|---:|
| CPU | `100m` | `250m` |
| Memory | `64Mi` | `200Mi` |

- **Request:** the amount Kubernetes uses when scheduling a pod. It is not a hard usage ceiling.
- **Limit:** the maximum resource amount the container can use.
- CPU usage above the CPU limit is throttled.
- If a container exceeds its memory limit, it can be terminated with an `OOMKilled` reason.

A panel showing close to 100% CPU utilisation from limits means the container is using almost all of its allowed CPU.

## 6. Create a CPU alert in Grafana

This example checks CPU usage as a percentage of each pod's configured CPU limit in the `demo` namespace.

In Grafana:

1. Open **Alerting → Alert rules**.
2. Click **New alert rule**.
3. Name the rule, for example `CPU Usage`.
4. Select the **Prometheus** data source and switch the query editor to **Code**.
5. Enter this PromQL query:

```promql
100 * sum by (pod) (
  rate(container_cpu_usage_seconds_total{
    namespace="demo",
    container!=""
  }[2m])
)
/
sum by (pod) (
  kube_pod_container_resource_limits{
    namespace="demo",
    resource="cpu"
  }
)
```

What the query does:

- `container_cpu_usage_seconds_total` is a counter of CPU time used by containers.
- `rate(...[2m])` calculates the average CPU usage rate over two minutes.
- `sum by (pod)` adds container CPU usage for each pod.
- `kube_pod_container_resource_limits` provides configured CPU limits.
- Dividing usage by the limit and multiplying by 100 gives CPU utilisation as a percentage of the limit.

Configure the alert condition:

- Threshold: **above 80**.
- Pending period: **1 minute** (or the duration required by your exercise).
- Summary: `High CPU on {{ $labels.pod }}`.
- Description: explain that the pod is using more than 80% of its CPU limit.
- Select the notification policy/contact point to receive the alert.
- Save the rule.

The `cpu-stress` pod should trigger the alert when its CPU usage remains above the threshold for the pending period.

> This query is specifically for `demo`. To monitor another namespace, change both `namespace="demo"` selectors. Pods without CPU limits may not appear because the query divides by the configured CPU limit.

## 7. Configure Gmail email notifications

This example uses a personal Gmail account and a Google App Password. Do not use your normal Gmail password.

### 7.1 Create a Gmail App Password

1. Open [Google Account Security](https://myaccount.google.com/security).
2. Enable **2-Step Verification** if it is not already enabled.
3. Open [App Passwords](https://myaccount.google.com/apppasswords).
4. Create an app password named `Grafana`.
5. Copy the generated 16-character password.

Remove spaces when entering the App Password into the Kubernetes Secret.

### 7.2 Create a Kubernetes Secret

Run this in your terminal. Enter your Gmail address and App Password when prompted. Do not commit these credentials to Git or share them.

```bash
read -r "GMAIL_USER?Enter your Gmail address: "
read -rs "SMTP_PASS?Enter your Gmail App Password: "
echo

kubectl create secret generic grafana-smtp \
  -n monitoring \
  --from-literal=user="$GMAIL_USER" \
  --from-literal=password="$SMTP_PASS" \
  --dry-run=client -o yaml | kubectl apply -f -

unset SMTP_PASS GMAIL_USER
```

### 7.3 Create the Grafana SMTP Helm values file

From the project directory, create:

```bash
vi grafana-smtp-values.yaml
```

Use this content, replacing `YOUR_GMAIL_ADDRESS` with the same Gmail address used in the Secret:

```yaml
grafana:
  grafana.ini:
    smtp:
      enabled: true
      host: smtp.gmail.com:587
      from_address: YOUR_GMAIL_ADDRESS
      from_name: Grafana Alerts
      startTLS_policy: MandatoryStartTLS

  envValueFrom:
    GF_SMTP_USER:
      secretKeyRef:
        name: grafana-smtp
        key: user
    GF_SMTP_PASSWORD:
      secretKeyRef:
        name: grafana-smtp
        key: password
```

`envValueFrom` makes Kubernetes populate Grafana's SMTP username and password from the Secret. This keeps the App Password out of the Helm values file.

### 7.4 Upgrade the Helm release

Apply the SMTP settings:

```bash
helm upgrade kps prometheus-community/kube-prometheus-stack \
  -n monitoring \
  --version 92.2.0 \
  -f grafana-smtp-values.yaml \
  --reset-values
```

`--reset-values` avoids retaining the earlier incorrect SMTP environment-variable configuration. If you have other custom Helm values, include those values files too before using this option.

Check Grafana:

```bash
kubectl get pods -n monitoring
```

Wait until the Grafana pod is fully ready (for example, `3/3 Running`).

If Grafana does not start, inspect its logs:

```bash
kubectl logs -n monitoring deployment/kps-grafana \
  -c grafana --tail=100
```

### 7.5 Test the email contact point

In Grafana:

1. Open **Alerting → Contact points**.
2. Create or open an Email contact point.
3. Enter the destination Gmail address.
4. Save the contact point.
5. Select **Test** to send a test notification.
6. Check the Gmail inbox and Spam folder.

If Gmail returns `535 Username and Password not accepted`, check that:

- The SMTP username is the full Gmail address.
- The App Password belongs to that same Gmail account.
- The App Password was copied correctly without spaces.
- 2-Step Verification is enabled and the App Password is still valid.

To replace the Secret after generating a new App Password, run the Secret creation command in section 7.2 again, then restart Grafana:

```bash
kubectl rollout restart deployment/kps-grafana -n monitoring
kubectl rollout status deployment/kps-grafana -n monitoring
```

Never print the Secret value or commit it to source control.

## 8. Troubleshooting

### Demo pod is not running

```bash
kubectl get pods -n demo
kubectl describe pod <pod-name> -n demo
kubectl logs <pod-name> -n demo
```

Check the pod Events and container logs. For the stress container, confirm `command: ["stress"]` is present.

### Grafana is not ready

```bash
kubectl get pods -n monitoring
kubectl describe pod <grafana-pod-name> -n monitoring
kubectl logs <grafana-pod-name> -n monitoring -c grafana --previous
```

The `--previous` option displays logs from the previous crashed container, when available.

### Grafana shows no metrics

- Confirm the Prometheus pod is running.
- Confirm the dashboard data source is Prometheus.
- Select namespace `demo`.
- Set the time range to **Last 15 minutes**.
- Confirm the demo pods are running.

### Only one pod appears in a CPU alert query

The query only returns pods that have both CPU usage metrics and configured CPU limits. Check the resource limits:

```bash
kubectl describe pod <pod-name> -n demo
```

### Check Helm releases

```bash
helm list -n monitoring
helm list -n dev1
```

## 9. Useful verification commands

```bash
# Check cluster nodes
kubectl get nodes

# Check monitoring components
kubectl get pods -n monitoring

# Check demo applications
kubectl get pods -n demo -o wide

# Check demo deployments
kubectl get deployments -n demo

# Check monitoring Helm release
helm status kps -n monitoring

# Check Grafana rollout
kubectl rollout status deployment/kps-grafana -n monitoring

# Check demo CPU and memory usage, if Metrics Server is available
kubectl top pods -n demo
```

## 10. Clean up

Only run these commands when you have finished the exercise and no longer need the demo resources.

Delete the demo namespace and its applications:

```bash
kubectl delete namespace demo
```

Uninstall the monitoring Helm release:

```bash
helm uninstall kps -n monitoring
```

Delete the SMTP Secret if it is no longer needed:

```bash
kubectl delete secret grafana-smtp -n monitoring
```

Inspect the namespace before deleting it:

```bash
kubectl get all -n monitoring
```

If you are sure the namespace is no longer needed:

```bash
kubectl delete namespace monitoring
```

Do not delete the `dev1` namespace as part of this demo cleanup; it contains a separate application deployment.

---

## Key takeaways

- Prometheus collects Kubernetes metrics; Grafana visualises them.
- Requests help the scheduler place pods; limits constrain container resource use.
- PromQL can calculate CPU utilisation relative to a pod's configured CPU limit.
- Grafana alert rules evaluate queries and notify a contact point.
- SMTP credentials belong in a Kubernetes Secret, not in a committed YAML file.
- For Helm-managed applications, keep intended configuration in the Helm chart or values files so future upgrades do not overwrite manual changes.
