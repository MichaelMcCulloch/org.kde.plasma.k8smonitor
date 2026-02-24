#!/bin/bash
# k8s-monitor.sh – Gathers CPU/memory metrics for nodes, pods, namespaces, and deployments.
# Usage: k8s-monitor.sh [kubeconfig_path]

set -o pipefail

KUBECONFIG_PATH="$1"
KUBECTL_ARGS=(--insecure-skip-tls-verify)

if [ -n "$KUBECONFIG_PATH" ] && [ "$KUBECONFIG_PATH" != "" ]; then
    KUBECTL_ARGS+=("--kubeconfig=$KUBECONFIG_PATH")
fi

k() { kubectl "${KUBECTL_ARGS[@]}" "$@"; }

# --- Age formatter (jq function) ---
AGE_FN='def age: (now - (. | fromdateiso8601)) | if . >= 86400 then "\(. / 86400 | floor)d\(. % 86400 / 3600 | floor)h" elif . >= 3600 then "\(. / 3600 | floor)h\(. % 3600 / 60 | floor)m" else "\(. / 60 | floor)m" end;'

# --- Gather raw data ---
NODES_RAW=$(k top nodes --no-headers 2>/dev/null || true)
NODES_JSON=$(k get nodes -o json 2>/dev/null) || NODES_JSON='{"items":[]}'

PODS_RAW=$(k top pods --all-namespaces --no-headers 2>&1)
PODS_EXIT=$?

PODS_JSON=$(k get pods --all-namespaces -o json 2>/dev/null) || PODS_JSON='{"items":[]}'

if [ $PODS_EXIT -ne 0 ]; then
    echo "$PODS_RAW" >&2
    exit $PODS_EXIT
fi

# --- Parse node metrics (merge top + age + status) ---
if [ -n "$NODES_RAW" ]; then
    NODES_TOP=$(echo "$NODES_RAW" | awk 'NF>=5 {print $1, $2, $3, $4, $5}' | \
        jq -Rsc '[split("\n")[] | select(length>0) | split(" ") |
            {name:.[0], cpu:.[1], cpuPct:.[2], mem:.[3], memPct:.[4]}]')
    NODES_META=$(echo "$NODES_JSON" | jq -c "$AGE_FN"'[.items[] | {
        name: .metadata.name,
        age: (.metadata.creationTimestamp | age),
        status: (if [.status.conditions[]? | select(.type=="Ready" and .status=="True")] | length > 0 then "Ready" else "NotReady" end)
    }]')
    NODES=$(jq -nc --argjson top "${NODES_TOP:-[]}" --argjson meta "${NODES_META:-[]}" '
        [$top[] | . as $t | ($meta[] | select(.name == $t.name)) // {age:"?",status:"?"} | $t + {age: .age, status: .status}]')
else
    NODES="[]"
fi

# --- Parse pod metrics (merge top + age + status) ---
if [ -n "$PODS_RAW" ]; then
    PODS_TOP=$(echo "$PODS_RAW" | awk 'NF>=4 {print $1, $2, $3, $4}' | \
        jq -Rsc '[split("\n")[] | select(length>0) | split(" ") |
            {namespace:.[0], name:.[1], cpu:.[2], mem:.[3]}]')
    PODS_META=$(echo "$PODS_JSON" | jq -c "$AGE_FN"'[.items[] | {
        name: .metadata.name,
        ns: .metadata.namespace,
        age: (.metadata.creationTimestamp | age),
        status: (
            if .metadata.deletionTimestamp then "Terminating"
            elif [.status.containerStatuses[]? | .state.waiting.reason // empty] | length > 0
                then ([.status.containerStatuses[] | .state.waiting.reason] | first)
            else .status.phase end
        )
    }]')
    PODS=$(jq -nc --argjson top "${PODS_TOP:-[]}" --argjson meta "${PODS_META:-[]}" '
        [$top[] | . as $t | ($meta[] | select(.name == $t.name and .ns == $t.namespace)) // {age:"?",status:"?"} | $t + {age: .age, status: .status}]')
else
    PODS="[]"
fi

# --- Aggregate by namespace ---
NAMESPACES=$(echo "$PODS" | jq -c '
    [group_by(.namespace)[] | {
        name: .[0].namespace,
        cpu: ([.[] | .cpu | gsub("[^0-9]";"") | tonumber] | add | tostring) + "m",
        mem: ([.[] | .mem | gsub("[^0-9]";"") | tonumber] | add | tostring) + "Mi",
        pods: length
    }]') || NAMESPACES="[]"

# --- Map pods to deployments via owner references ---
DEPLOYMENTS=$(echo "$PODS_JSON" | jq -c --argjson metrics "$PODS" '
    [.items[] |
        {
            namespace: .metadata.namespace,
            pod: .metadata.name,
            status: .status.phase,
            deploy: (
                [.metadata.ownerReferences[]? | select(.kind == "ReplicaSet")] |
                if length > 0 then .[0].name | split("-") | .[:-1] | join("-")
                else null end
            )
        }
    ] |
    map(select(.deploy != null)) as $owners |
    [
        $owners[] |
        . as $o |
        ($metrics[] | select(.name == $o.pod and .namespace == $o.namespace)) // {cpu:"0m",mem:"0Mi"} |
        {
            deploy: $o.deploy,
            namespace: $o.namespace,
            podstatus: $o.status,
            cpu: (.cpu | gsub("[^0-9]";"") | tonumber),
            mem: (.mem | gsub("[^0-9]";"") | tonumber)
        }
    ] |
    [group_by(.deploy + "/" + .namespace)[] |
    {
        name: .[0].deploy,
        namespace: .[0].namespace,
        cpu: ([.[].cpu] | add | tostring) + "m",
        mem: ([.[].mem] | add | tostring) + "Mi",
        pods: length,
        status: (if [.[].podstatus | select(. != "Running")] | length > 0 then ([.[].podstatus | select(. != "Running")] | first) else "Running" end)
    }]') || DEPLOYMENTS="[]"

# --- Unhealthy pods ---
UNHEALTHY=$(echo "$PODS_JSON" | jq -c '[.items[] |
    select(.status.phase != "Running" and .status.phase != "Succeeded") |
    {name: .metadata.name, namespace: .metadata.namespace, status: .status.phase}]') || UNHEALTHY="[]"

# --- Total pod count ---
TOTAL=$(echo "$PODS" | jq 'length') || TOTAL=0

# --- Assemble final JSON with jq (compact, single-line) ---
jq -nc \
    --argjson nodes "$NODES" \
    --argjson pods "$PODS" \
    --argjson namespaces "$NAMESPACES" \
    --argjson deployments "$DEPLOYMENTS" \
    --argjson unhealthy "$UNHEALTHY" \
    --argjson total "$TOTAL" \
    '{nodes:$nodes, pods:$pods, namespaces:$namespaces, deployments:$deployments, unhealthy:$unhealthy, total:$total}'