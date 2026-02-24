#!/bin/bash
# k8s-monitor.sh – Single kubectl call per invocation, designed for async parallel use.
# Usage: k8s-monitor.sh <mode> [kubeconfig_path]
#   Modes: top-nodes | meta-nodes | top-pods | meta-pods

set -o pipefail

MODE="${1:-top-nodes}"
KUBECONFIG_PATH="$2"
KUBECTL_ARGS=(--insecure-skip-tls-verify)

if [ -n "$KUBECONFIG_PATH" ] && [ "$KUBECONFIG_PATH" != "" ]; then
    KUBECTL_ARGS+=("--kubeconfig=$KUBECONFIG_PATH")
fi

k() { kubectl "${KUBECTL_ARGS[@]}" "$@"; }

AGE_FN='def age: (now - (. | fromdateiso8601)) | if . >= 86400 then "\(. / 86400 | floor)d\(. % 86400 / 3600 | floor)h" elif . >= 3600 then "\(. / 3600 | floor)h\(. % 3600 / 60 | floor)m" else "\(. / 60 | floor)m" end;'

case "$MODE" in

# ─── ~70ms: node CPU/memory metrics ───
top-nodes)
    RAW=$(k top nodes --no-headers 2>/dev/null || true)
    if [ -n "$RAW" ]; then
        echo "$RAW" | awk 'NF>=5 {print $1, $2, $3, $4, $5}' | \
            jq -Rsc '{mode:"top-nodes", nodes: [split("\n")[] | select(length>0) | split(" ") |
                {name:.[0], cpu:.[1], cpuPct:.[2], mem:.[3], memPct:.[4]}]}'
    else
        echo '{"mode":"top-nodes","nodes":[]}'
    fi
    ;;

# ─── ~80ms: node age + status ───
meta-nodes)
    RAW=$(k get nodes -o json 2>/dev/null) || RAW='{"items":[]}'
    echo "$RAW" | jq -c "$AGE_FN"'{mode:"meta-nodes", nodes: [.items[] | {
        name: .metadata.name,
        age: (.metadata.creationTimestamp | age),
        status: (if [.status.conditions[]? | select(.type=="Ready" and .status=="True")] | length > 0 then "Ready" else "NotReady" end)
    }]}'
    ;;

# ─── ~75ms: pod CPU/memory + namespace aggregation ───
top-pods)
    RAW=$(k top pods --all-namespaces --no-headers 2>&1)
    if [ $? -ne 0 ]; then echo "$RAW" >&2; exit 1; fi
    echo "$RAW" | awk 'NF>=4 {print $1, $2, $3, $4}' | \
        jq -Rsc '{mode:"top-pods",
            pods: [split("\n")[] | select(length>0) | split(" ") |
                {namespace:.[0], name:.[1], cpu:.[2], mem:.[3]}],
            namespaces: ([split("\n")[] | select(length>0) | split(" ") |
                {namespace:.[0], cpu:.[2], mem:.[3]}] |
                group_by(.namespace) | [.[] | {
                    name: .[0].namespace,
                    cpu: ([.[] | .cpu | gsub("[^0-9]";"") | tonumber] | add | tostring) + "m",
                    mem: ([.[] | .mem | gsub("[^0-9]";"") | tonumber] | add | tostring) + "Mi",
                    pods: length
                }]),
            total: [split("\n")[] | select(length>0)] | length
        }'
    ;;

# ─── ~400ms: pod age/status + deployments + unhealthy ───
meta-pods)
    RAW=$(k get pods --all-namespaces -o json 2>/dev/null) || RAW='{"items":[]}'
    echo "$RAW" | jq -c "$AGE_FN"'{
        mode: "meta-pods",
        podsMeta: [.items[] | {
            name: .metadata.name,
            ns: .metadata.namespace,
            age: (.metadata.creationTimestamp | age),
            status: (
                if .metadata.deletionTimestamp then "Terminating"
                elif [.status.containerStatuses[]? | .state.waiting.reason // empty] | length > 0
                    then ([.status.containerStatuses[] | .state.waiting.reason] | first)
                else .status.phase end
            )
        }],
        deployments: (
            [.items[] |
                { namespace: .metadata.namespace, pod: .metadata.name, status: .status.phase,
                  deploy: ([.metadata.ownerReferences[]? | select(.kind == "ReplicaSet")] |
                    if length > 0 then .[0].name | split("-") | .[:-1] | join("-") else null end) }
            ] |
            map(select(.deploy != null)) |
            group_by(.deploy + "/" + .namespace) |
            [.[] | {
                name: .[0].deploy,
                namespace: .[0].namespace,
                pods: length,
                status: (if [.[].status | select(. != "Running")] | length > 0
                         then ([.[].status | select(. != "Running")] | first) else "Running" end)
            }]
        ),
        unhealthy: [.items[] |
            select(.status.phase != "Running" and .status.phase != "Succeeded" and (.metadata.deletionTimestamp | not)) |
            {name: .metadata.name, namespace: .metadata.namespace, status: .status.phase}]
    }'
    ;;

*)
    echo "Unknown mode: $MODE" >&2; exit 1 ;;
esac