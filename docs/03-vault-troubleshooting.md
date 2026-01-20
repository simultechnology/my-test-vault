# Vault トラブルシューティング

よくあるエラーとその解決方法をまとめています。

## 目次

1. [認証・権限関連](#認証権限関連)
2. [接続関連](#接続関連)
3. [AppRole関連](#approle関連)
4. [開発モード関連](#開発モード関連)

---

## 認証・権限関連

### Token期限切れエラー

**症状：**
```bash
vault kv get secret/myapp/config
# Error: token has expired
```

または
```bash
vault token lookup
# Error: permission denied
```

**原因：**
Tokenの有効期限（TTL）が切れています。

**解決方法：**

1. **新しいTokenでログインし直す**
   ```bash
   # rootトークンに戻す（開発モードの場合）
   export VAULT_TOKEN='root'

   # AppRoleの場合は再ログイン
   vault write auth/apps/login \
       role_id="$ROLE_ID" \
       secret_id="$SECRET_ID"
   ```

2. **期限切れ前にTokenを更新する**
   ```bash
   # Tokenの残り時間を確認
   vault token lookup -format=json | jq '.data.ttl'

   # Tokenを更新（延長）
   vault token renew
   ```

3. **より長いTTLでRoleを作成する**
   ```bash
   vault write auth/apps/role/myapp-reader \
       token_policies="myapp-readonly" \
       token_ttl=4h \
       token_max_ttl=24h
   ```

---

### "permission denied" エラー（403）

**症状：**
```bash
vault kv get secret/myapp/config
# Error: permission denied
```

**原因と解決方法：**

1. **Tokenに適切なPolicyが付与されていない**
   ```bash
   # 現在のTokenに付与されているPolicyを確認
   vault token lookup
   ```

2. **Policyが存在しない**
   ```bash
   # Policy一覧を確認
   vault policy list

   # 必要なPolicyが存在しなければ作成
   vault policy write myapp-readonly policies/myapp-readonly.hcl
   ```

3. **Policyのパスが正しくない**

   KV v2の場合、実際のパスには `data/` が含まれます：
   ```hcl
   # NG: KV v1の書き方
   path "secret/myapp/*" { ... }

   # OK: KV v2の書き方
   path "secret/data/myapp/*" { ... }
   ```

4. **Roleを作成した後にPolicyを作成した**

   Role作成時にPolicyが存在しないと、Tokenに正しく権限が付与されません。
   新しいsecret_idを生成して再ログインしてください：
   ```bash
   vault write -f auth/apps/role/myapp-reader/secret-id
   # 新しいsecret_idでログイン
   ```

---

## 接続関連

### "Vault is sealed" エラー

**症状：**
```bash
vault status
# Sealed: true
```

**原因と解決方法：**

1. **開発モードで起動していない**
   ```bash
   # 開発モードで起動（自動unsealed）
   vault server -dev -dev-root-token-id="root"
   ```

2. **本番モードの場合はunsealが必要**
   ```bash
   vault operator unseal <unseal-key>
   ```

### 接続できない / Connection refused

**症状：**
```bash
vault status
# Error: connection refused
```

**原因と解決方法：**

1. **VAULT_ADDRが正しく設定されていない**
   ```bash
   export VAULT_ADDR='http://127.0.0.1:8200'
   ```

2. **Vaultサーバーが起動していない**
   ```bash
   # プロセス確認
   ps aux | grep vault

   # 起動
   vault server -dev -dev-root-token-id="root" &
   ```

3. **ポートが異なる**
   ```bash
   # 実際のポートを確認してVAULT_ADDRを設定
   ```

---

## AppRole関連

### "no handler for route" または 404 エラー

**症状：**
```bash
vault write auth/approle/login role_id=... secret_id=...
# Error: no handler for route "auth/approle/login"
```

**原因：**
AppRoleがカスタムパスでマウントされている可能性があります。
企業環境では `approle` ではなく `apps` などの独自パスが使われていることがあります。

**解決方法：**

1. 正しいマウントパスを確認：
   ```bash
   vault auth list
   ```

2. 出力からAppRoleのパスを確認：
   ```
   Path        Type       ...
   ----        ----       ...
   apps/       approle    ...   ← この場合 "apps" がパス
   ```

3. 正しいパスでログイン：
   ```bash
   # 標準パスの場合
   vault write auth/approle/login role_id=... secret_id=...

   # カスタムパス "apps" の場合
   vault write auth/apps/login role_id=... secret_id=...
   ```

**API（curl）の場合：**
```bash
# 標準パス
curl -X POST https://<vault-server>:8200/v1/auth/approle/login \
  -d '{"role_id":"...","secret_id":"..."}'

# カスタムパス "apps" の場合
curl -X POST https://<vault-server>:8200/v1/auth/apps/login \
  -d '{"role_id":"...","secret_id":"..."}'
```

### AppRoleが有効化されていない

**症状：**
```bash
vault write auth/approle/login ...
# Error: no handler for route
```

**解決方法：**
```bash
# AppRoleを有効化
vault auth enable approle

# または、カスタムパスで有効化
vault auth enable -path=apps approle
```

### secret_idの使用回数超過

**症状：**
```bash
vault write auth/approle/login role_id=... secret_id=...
# Error: invalid secret id
```

**原因：**
secret_idには使用回数制限（`secret_id_num_uses`）が設定されている場合があります。

**解決方法：**
```bash
# 新しいsecret_idを生成
vault write -f auth/apps/role/<role-name>/secret-id
```

---

## 開発モード関連

### 再起動後にデータが消えた

**症状：**
- Policy、Role、シークレットがすべて消えている
- `vault policy list` でdefaultとrootしか表示されない

**原因：**
開発モード（`-dev`）はインメモリストレージを使用するため、再起動するとデータが消えます。

**解決方法：**

1. **学習用と割り切る** - 毎回セットアップし直す

2. **セットアップスクリプトを作成する**
   ```bash
   #!/bin/bash
   export VAULT_ADDR='http://127.0.0.1:8200'
   export VAULT_TOKEN='root'

   # Policy作成
   vault policy write myapp-readonly policies/myapp-readonly.hcl
   vault policy write myapp-admin policies/myapp-admin.hcl

   # AppRole有効化とRole作成
   vault auth enable -path=apps approle
   vault write auth/apps/role/myapp-reader \
       token_policies="myapp-readonly" \
       token_ttl=1h

   # シークレット作成
   vault kv put secret/myapp/config \
       username="admin" \
       password="secret123"
   ```

3. **本番構成で起動する**（データを永続化したい場合）
   ```hcl
   # config.hcl
   storage "file" {
     path = "./vault-data"
   }

   listener "tcp" {
     address = "127.0.0.1:8200"
     tls_disable = true
   }

   disable_mlock = true
   ui = true
   ```
   ```bash
   vault server -config=config.hcl
   ```

---

## デバッグのヒント

### 現在の状態を確認するコマンド

```bash
# Vaultの状態
vault status

# 現在のToken情報
vault token lookup

# Policy一覧
vault policy list

# 認証方式一覧
vault auth list

# シークレットエンジン一覧
vault secrets list

# AppRoleのRole一覧
vault list auth/apps/role
```

### 詳細なエラー情報を得る

```bash
# 環境変数でデバッグ出力を有効化
export VAULT_LOG_LEVEL=debug
```

---

## 関連ドキュメント

- [01-vault-concepts.md](./01-vault-concepts.md) - 基本概念の理解
- [02-vault-hands-on-guide.md](./02-vault-hands-on-guide.md) - ハンズオン手順
