#!/bin/bash

KUBECONFIG_PATH="$1"

KUBECTL_ARGS=("get" "pods" "--insecure-skip-tls-verify" "--all-namespaces" "-o" "json")

if [ -n "$KUBECONFIG_PATH" ] && [ "$KUBECONFIG_PATH" != "" ]; then
    KUBECTL_ARGS+=("--kubeconfig=$KUBECONFIG_PATH")
fi

RESULT=$(kubectl "${KUBECTL_ARGS[@]}" 2>&1)
EXIT_CODE=$?

if [ $EXIT_CODE -ne 0 ]; then
    echo "$RESULT" >&2
    exit $EXIT_CODE
fi

echo "$RESULT" | jq -c '{
  total: (.items | length),
  unhealthy: [.items[] | select(.status.phase != "Running" and .status.phase != "Succeeded") | {name: .metadata.name, namespace: .metadata.namespace, status: .status.phase}]
}'