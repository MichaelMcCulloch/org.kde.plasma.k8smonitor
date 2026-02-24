# K8s Monitor – KDE Plasma Widget

A KDE Plasma 6 panel widget that monitors your Kubernetes cluster, showing CPU/memory usage across nodes, namespaces, deployments, and pods in an htop-style tabbed view.

![Kubernetes](k8s-monitor/Kubernetes_logo.svg)

## Features

- **Panel indicator** — Kubernetes logo with pod health count, total CPU, and total memory at a glance
- **4-tab popup** — sortable tables for Nodes, Namespaces, Deployments, and Pods
- **Async data fetching** — 4 independent kubectl calls run in parallel; each tab renders as its data arrives
- **Persistent sort** — column sort order is preserved across refreshes
- **k9s integration** — one-click button to launch k9s in a terminal (auto-hidden if k9s isn't installed)
- **Unhealthy pod banner** — highlights non-running pods (excluding terminating)

## Requirements

- KDE Plasma 6
- `kubectl` configured with cluster access
- `jq` for JSON processing
- `metrics-server` running in-cluster (for `kubectl top` data)
- `k9s` (optional, for the terminal launch button)

## Install

```bash
git clone https://github.com/MichaelMcCulloch/org.kde.plasma.k8smonitor.git
cd org.kde.plasma.k8smonitor
make install
```

Then restart plasmashell:

```bash
kquitapp6 plasmashell && kstart plasmashell
```

Add the **K8s Monitor** widget to your panel.

## Configuration

Right-click the widget → **Configure…**

| Setting          | Default                  | Description                      |
| ---------------- | ------------------------ | -------------------------------- |
| Kubeconfig Path  | _(empty — uses default)_ | Path to a custom kubeconfig file |
| Refresh Interval | 30s                      | How often to poll the cluster    |

## Architecture

```mermaid
flowchart LR
    subgraph "Shell Script (4 parallel modes)"
        A1["top-nodes ~70ms"] --> B1["Node CPU/mem"]
        A2["meta-nodes ~80ms"] --> B2["Node age/status"]
        A3["top-pods ~75ms"] --> B3["Pod CPU/mem + NS agg"]
        A4["meta-pods ~400ms"] --> B4["Pod age/status + Deploys + Unhealthy"]
    end

    subgraph "main.qml (Model)"
        B1 --> M["dispatch() → incremental merge"]
        B2 --> M
        B3 --> M
        B4 --> M
        M --> D1[nodeData]
        M --> D2[podData]
        M --> D3[namespaceData]
        M --> D4[deploymentData]
    end

    subgraph "MetricsTable (ViewModel)"
        D1 --> V1["Sorted displayModel"]
        D2 --> V2["Sorted displayModel"]
        D3 --> V3["Sorted displayModel"]
        D4 --> V4["Sorted displayModel"]
    end

    subgraph "View"
        V1 --> T1["Nodes Tab"]
        V2 --> T2["Pods Tab"]
        V3 --> T3["Namespaces Tab"]
        V4 --> T4["Deployments Tab"]
    end
```

**Data pipeline modes** (run in parallel):

| Mode         | kubectl call                | Time   | Updates                                |
| ------------ | --------------------------- | ------ | -------------------------------------- |
| `top-nodes`  | `kubectl top nodes`         | ~70ms  | Node CPU/mem, compact totals           |
| `meta-nodes` | `kubectl get nodes -o json` | ~80ms  | Node age + status                      |
| `top-pods`   | `kubectl top pods`          | ~75ms  | Pod CPU/mem, namespace aggregation     |
| `meta-pods`  | `kubectl get pods -o json`  | ~400ms | Pod age/status, deployments, unhealthy |

## License

MIT
