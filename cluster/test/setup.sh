#!/usr/bin/env bash
set -aeuo pipefail

echo "Running setup.sh"
echo "Creating cloud credential secret..."
${KUBECTL} -n crossplane-system create secret generic provider-secret --from-literal=credentials="${UPTEST_CLOUD_CREDENTIALS}" --dry-run=client -o yaml | ${KUBECTL} apply -f -

echo "Creating the model credential secret referenced by the Credential example..."
# credentialValues is a map, so every key of this Secret becomes one credential
# value passed to LiteLLM.
${KUBECTL} -n crossplane-system create secret generic model-credentials --from-literal=api_key="${UPTEST_MODEL_API_KEY:-placeholder}" --dry-run=client -o yaml | ${KUBECTL} apply -f -

echo "Creating the key token secret referenced by the KeyBlock example..."
${KUBECTL} -n crossplane-system create secret generic example-key-connection --from-literal=attribute.key="${UPTEST_LITELLM_KEY_TOKEN:-sk-placeholder}" --dry-run=client -o yaml | ${KUBECTL} apply -f -

echo "Creating the secrets referenced by the MCPServer and JWTKeyMapping examples..."
${KUBECTL} -n crossplane-system create secret generic mcp-server-url --from-literal=url="${UPTEST_MCP_SERVER_URL:-https://mcp.example.com/mcp}" --dry-run=client -o yaml | ${KUBECTL} apply -f -
${KUBECTL} -n crossplane-system create secret generic jwt-claim-value --from-literal=value="${UPTEST_JWT_CLAIM_VALUE:-example-claim-value}" --dry-run=client -o yaml | ${KUBECTL} apply -f -

echo "Waiting until provider is healthy..."
${KUBECTL} wait provider.pkg --all --for condition=Healthy --timeout 5m

echo "Waiting for all pods to come online..."
${KUBECTL} -n crossplane-system wait --for=condition=Available deployment --all --timeout=5m

echo "Creating a default provider config..."
cat <<EOF | ${KUBECTL} apply -f -
apiVersion: litellm.crossplane.io/v1beta1
kind: ProviderConfig
metadata:
  name: default
spec:
  credentials:
    source: Secret
    secretRef:
      name: provider-secret
      namespace: crossplane-system
      key: credentials
EOF

echo "Creating a default cluster provider config (v2-style)..."
cat <<EOF | ${KUBECTL} apply -f -
apiVersion: litellm.m.crossplane.io/v1beta1
kind: ClusterProviderConfig
metadata:
  name: default
spec:
  credentials:
    source: Secret
    secretRef:
      name: provider-secret
      namespace: crossplane-system
      key: credentials
EOF

${KUBECTL} wait provider.pkg --all --for condition=Healthy --timeout 5m
${KUBECTL} -n crossplane-system wait --for=condition=Available deployment --all --timeout=5m
