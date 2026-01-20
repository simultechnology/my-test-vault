#!/bin/bash

# Kill any existing vault instance
pkill vault

# Start Vault in dev mode
# -dev: Developer mode (unsealed, in-memory)
# -dev-root-token-id: Fix the root token so it's easy to remember
echo "Starting Vault server..."
nohup vault server -dev -dev-root-token-id="root" > vault.log 2>&1 &

echo "Vault started in background. Logs are in vault.log"
echo "Root Token: root"
echo "Address: http://127.0.0.1:8200"
echo ""
echo "Run the following to set your environment variables:"
echo "export VAULT_ADDR='http://127.0.0.1:8200'"
echo "export VAULT_TOKEN='root'"
