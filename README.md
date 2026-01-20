# HashiCorp Vault Learning Path

This project serves as a local playground to master HashiCorp Vault, specifically focusing on **Policies** and **AppRole** authentication.

## 🎯 Goal
Master the basics of HashiCorp Vault operations locally.

## 🛠 Environment
- **Mode**: Local Dev Server (`vault server -dev`)
- **Storage**: In-memory (resets on restart)
- **Interface**: CLI

## 📚 Curriculum

### 1. Environment Setup
- **Start Server**: Use `scripts/start_vault.sh` to run the server.
- **Configure Shell**: Source `setup_env.sh` to set `VAULT_ADDR` and `VAULT_TOKEN`.

### 2. Basic Operations (KV Engine)
- Enable KV engine (v2).
- Practice writing, reading, and deleting secrets.

### 3. Policy Management
- Learn HCL policy syntax.
- Create policy files (e.g., `policies/read-only.hcl`).
- Upload and test policies.

### 4. AppRole Authentication
- Enable `approle` auth path.
- Create Roles users/apps.
- Generate `role_id` and `secret_id`.
- Authenticate and verify token capabilities.

## 🚀 Getting Started

1. **Start the Vault Server**
   ```bash
   ./scripts/start_vault.sh
   ```

2. **Setup Environment Variables**
   ```bash
   source ./setup_env.sh
   ```

3. **Check Status**
   ```bash
   vault status
   ```
