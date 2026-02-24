#!/bin/bash

RESOURCE_KIND="$1"
NAMESPACES="$2"
KUBECONFIG_PATH="$3"

if [ -z "$RESOURCE_KIND" ]; then
    echo '{"status":"Error","count":0,"resources":[]}' >&2
    exit 1
fi

KUBECTL_ARGS=("get" "$RESOURCE_KIND" "--insecure-skip-tls-verify")

if [ -n "$KUBECONFIG_PATH" ] && [ "$KUBECONFIG_PATH" != "''" ]; then
    KUBECTL_ARGS+=("--kubeconfig=$KUBECONFIG_PATH")
fi

if [ "$NAMESPACES" = "all" ]; then
    KUBECTL_ARGS+=("--all-namespaces")
elif [ -n "$NAMESPACES" ] && [ "$NAMESPACES" != "''" ]; then
    KUBECTL_ARGS+=("-n" "$NAMESPACES")
fi

KUBECTL_ARGS+=("-o" "json")

RESULT=$(kubectl "${KUBECTL_ARGS[@]}" 2>&1)
EXIT_CODE=$?

if [ $EXIT_CODE -ne 0 ]; then
    echo "$RESULT" >&2
    exit $EXIT_CODE
fi

# Use jq to format the output
RESOURCES=$(echo "$RESULT" | jq -c '.items | map({
    name: .metadata.name,
    namespace: (.metadata.namespace // ""),
    status: (.status.phase // .status.conditions[-1].type // "N/A")
})')
COUNT=$(echo "$RESOURCES" | jq '. | length')

echo "{\"status\":\"OK\",\"count\":$COUNT,\"resources\":$RESOURCES}"