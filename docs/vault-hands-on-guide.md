# HashiCorp Vault ハンズオン手順書

この手順書では、Vaultの基本操作を一通り体験できます。

## 目次

1. [事前準備](#1-事前準備)
2. [Vaultサーバーの起動](#2-vaultサーバーの起動)
3. [Web UIでのログイン](#3-web-uiでのログイン)
4. [基本的なシークレット操作](#4-基本的なシークレット操作)
5. [Policyの作成と管理](#5-policyの作成と管理)
6. [AppRole認証の設定](#6-approle認証の設定)
7. [Token管理](#7-token管理)
8. [クリーンアップ](#8-クリーンアップ)

---

## 1. 事前準備

### Vaultのインストール確認

```bash
vault version
```

インストールされていない場合：
```bash
# macOS (Homebrew)
brew install vault

# または公式サイトからダウンロード
# https://developer.hashicorp.com/vault/downloads
```

---

## 2. Vaultサーバーの起動

### 開発モードで起動

開発モード（`-dev`）は学習・テスト用です。データはメモリ上に保存され、再起動すると消えます。

```bash
# バックグラウンドで起動
vault server -dev -dev-root-token-id="root" &

# または、ログを確認しながら起動（別ターミナルで実行）
vault server -dev -dev-root-token-id="root"
```

**オプションの説明：**
- `-dev`: 開発モード（自動でunseal、インメモリストレージ）
- `-dev-root-token-id="root"`: ルートトークンを"root"に固定（覚えやすい）

### 環境変数の設定

**重要**: 以降のすべてのコマンドで必要です。

```bash
export VAULT_ADDR='http://127.0.0.1:8200'
export VAULT_TOKEN='root'
```

### 起動確認

```bash
vault status
```

以下のような出力が表示されれば成功：
```
Key             Value
---             -----
Seal Type       shamir
Initialized     true
Sealed          false      ← falseなら正常
...
```

---

## 3. Web UIでのログイン

VaultにはWeb UIが付属しています。CLIと同じ操作をブラウザから行えます。

### 3.1 UIにアクセス

ブラウザで以下のURLを開きます：

```
http://127.0.0.1:8200/ui
```

### 3.2 Token認証でログイン（推奨）

最もシンプルな方法です。

1. **Method** ドロップダウンで `Token` を選択
2. **Token** 欄に `root` と入力
3. **Sign In** をクリック

```
Method: Token
Token:  root
```

### 3.3 AppRole認証でログイン

アプリケーション用の認証方式でもUIからログインできます（AppRole設定後に利用可能）。

1. CLIでrole_idとsecret_idを取得：
```bash
vault read -field=role_id auth/approle/role/myapp-reader/role-id
vault write -f -field=secret_id auth/approle/role/myapp-reader/secret-id
```

2. **Method** ドロップダウンで `AppRole` を選択
3. 取得した値を入力：
   - **Role ID**: 上で取得したrole_id
   - **Secret ID**: 上で取得したsecret_id
4. **Sign In** をクリック

### 3.4 UIでできること

ログイン後、以下の操作がGUIで行えます：

| メニュー | 機能 |
|---------|------|
| **Secrets** | シークレットの閲覧・作成・編集・削除 |
| **Access** | 認証方式の管理、エンティティ、グループ |
| **Policies** | Policyの作成・編集・削除 |
| **Tools** | トークンのラップ、ランダム生成、ハッシュ等 |

---

## 4. 基本的なシークレット操作

Vaultの主要機能はシークレット（秘密情報）の安全な保管です。

### 4.1 シークレットの書き込み

```bash
vault kv put secret/myapp/config \
    username="admin" \
    password="secret123" \
    api_key="abc123"
```

**解説：**
- `secret/` は KV (Key-Value) シークレットエンジンのデフォルトパス
- `myapp/config` は自由に決められるパス
- `key=value` 形式で複数の値を保存可能

### 4.2 シークレットの読み取り

```bash
# 全データを表示
vault kv get secret/myapp/config

# 特定のフィールドだけ取得
vault kv get -field=password secret/myapp/config

# JSON形式で取得（スクリプトで使いやすい）
vault kv get -format=json secret/myapp/config
```

### 4.3 シークレットの更新

```bash
vault kv put secret/myapp/config \
    username="admin" \
    password="newpassword456" \
    api_key="xyz789"
```

**注意**: KV v2はバージョン管理されているため、古いバージョンも残ります。

### 4.4 バージョン履歴の確認

```bash
# メタデータ（バージョン履歴）を表示
vault kv metadata get secret/myapp/config

# 特定バージョンを取得
vault kv get -version=1 secret/myapp/config
```

### 4.5 シークレットの一覧表示

```bash
vault kv list secret/
vault kv list secret/myapp/
```

### 4.6 シークレットの削除

```bash
# ソフト削除（復元可能）
vault kv delete secret/myapp/config

# 特定バージョンを完全削除
vault kv destroy -versions=1 secret/myapp/config

# 全バージョンを完全削除
vault kv destroy -versions=all secret/myapp/config

# メタデータも含めて完全削除
vault kv metadata delete secret/myapp/config
```

---

## 5. Policyの作成と管理

Policyはアクセス制御のルールを定義します。「誰が」「何に」「どんな操作を」できるかを制御します。

### 5.1 Policyの基本構文

Policyは HCL (HashiCorp Configuration Language) で記述します。

```hcl
# パスに対するアクセス権を定義
path "secret/data/myapp/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
```

**capabilities（権限）の種類：**
| 権限 | 説明 |
|------|------|
| `create` | 新規作成 |
| `read` | 読み取り |
| `update` | 更新 |
| `delete` | 削除 |
| `list` | 一覧表示 |
| `sudo` | root権限が必要な操作 |
| `deny` | 明示的に拒否 |

### 5.2 読み取り専用Policyの作成

ファイルを作成：
```bash
cat > policies/myapp-readonly.hcl << 'EOF'
# myappのシークレットを読み取りのみ許可
path "secret/data/myapp/*" {
  capabilities = ["read", "list"]
}

path "secret/metadata/myapp/*" {
  capabilities = ["read", "list"]
}
EOF
```

Vaultに登録：
```bash
vault policy write myapp-readonly policies/myapp-readonly.hcl
```

### 5.3 管理者用Policyの作成

```bash
cat > policies/myapp-admin.hcl << 'EOF'
# myappのシークレットに対して全操作許可
path "secret/data/myapp/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "secret/metadata/myapp/*" {
  capabilities = ["read", "list", "delete"]
}

# ソフト削除したシークレットの操作
path "secret/delete/myapp/*" {
  capabilities = ["update"]
}

path "secret/undelete/myapp/*" {
  capabilities = ["update"]
}
EOF

vault policy write myapp-admin policies/myapp-admin.hcl
```

### 5.4 Policy の確認

```bash
# 一覧表示
vault policy list

# 内容を確認
vault policy read myapp-readonly
```

### 5.5 Policy の削除

```bash
vault policy delete myapp-readonly
```

---

## 6. AppRole認証の設定

AppRoleはアプリケーション向けの認証方式です。`role_id`（ユーザー名のようなもの）と`secret_id`（パスワードのようなもの）を使って認証します。

### 6.1 AppRole認証の有効化

```bash
vault auth enable approle
```

確認：
```bash
vault auth list
```

**カスタムパスでマウントする場合：**

企業環境では、セキュリティや命名規則の理由からカスタムパスでマウントされていることがあります。

```bash
# カスタムパス "apps" でマウント
vault auth enable -path=apps approle
```

この場合、以降のコマンドは `approle` の代わりに `apps` を使用します：

| 標準パス | カスタムパス（例: apps） |
|---------|------------------------|
| `auth/approle/role/...` | `auth/apps/role/...` |
| `auth/approle/login` | `auth/apps/login` |

現在のマウントパスを確認するには：
```bash
vault auth list
```

出力例：
```
Path        Type       ...
----        ----       ...
apps/       approle    ...   ← カスタムパス "apps" でマウント
approle/    approle    ...   ← 標準パス
```

### 6.2 ロールの作成

```bash
vault write auth/approle/role/myapp-reader \
    token_policies="myapp-readonly" \
    token_ttl=1h \
    token_max_ttl=4h \
    secret_id_ttl=24h \
    secret_id_num_uses=10
```

**パラメータの説明：**
| パラメータ | 説明 |
|-----------|------|
| `token_policies` | このロールに付与するPolicy |
| `token_ttl` | 発行されるトークンの有効期間 |
| `token_max_ttl` | トークンの最大有効期間（更新しても超えられない） |
| `secret_id_ttl` | secret_idの有効期間 |
| `secret_id_num_uses` | secret_idの使用回数制限（0=無制限） |

### 6.3 ロール一覧と詳細確認

```bash
# 一覧
vault list auth/approle/role

# 詳細
vault read auth/approle/role/myapp-reader
```

### 6.4 role_id の取得

`role_id`はロールの識別子で、通常は固定値です。

```bash
vault read auth/approle/role/myapp-reader/role-id
```

出力例：
```
Key        Value
---        -----
role_id    bc2be7cd-bbcf-1ac5-7e0d-e641fbcf39a4
```

### 6.5 secret_id の生成

`secret_id`は使い捨てのパスワードのようなものです。必要に応じて何度でも生成できます。

```bash
vault write -f auth/approle/role/myapp-reader/secret-id
```

出力例：
```
Key                   Value
---                   -----
secret_id             a25eb576-83e4-94de-f709-60ccdf4b4487
secret_id_accessor    ...
secret_id_num_uses    10
secret_id_ttl         24h
```

### 6.6 AppRoleでログイン

```bash
# 変数に保存
ROLE_ID="<上で取得したrole_id>"
SECRET_ID="<上で取得したsecret_id>"

# ログイン
vault write auth/approle/login \
    role_id="$ROLE_ID" \
    secret_id="$SECRET_ID"
```

成功すると新しいトークンが発行されます：
```
Key                     Value
---                     -----
token                   hvs.CAESI...
token_accessor          ...
token_duration          1h
token_policies          ["default" "myapp-readonly"]
```

### 6.7 取得したトークンでアクセス

```bash
# トークンを環境変数に設定
export VAULT_TOKEN="<上で取得したtoken>"

# シークレットにアクセス
vault kv get secret/myapp/config

# 書き込みを試す（readonlyなので失敗するはず）
vault kv put secret/myapp/test value="test"
# → Error: permission denied
```

### 6.8 ロールの削除

```bash
vault delete auth/approle/role/myapp-reader
```

---

## 7. Token管理

### 7.1 現在のトークン情報を確認

```bash
vault token lookup
```

### 7.2 新しいトークンの作成

```bash
# Policyを指定してトークンを作成
vault token create \
    -policy="myapp-readonly" \
    -ttl=30m \
    -display-name="test-token"
```

### 7.3 トークンの更新（有効期限の延長）

```bash
# 自分のトークンを更新
vault token renew

# 特定のトークンを更新（root権限が必要）
vault token renew <token>
```

### 7.4 トークンの無効化

```bash
# 特定のトークンを無効化
vault token revoke <token>

# アクセサーで無効化（トークン自体を知らなくてもOK）
vault token revoke -accessor <accessor>

# 自分のトークンを無効化
vault token revoke -self
```

### 7.5 トークンの階層構造

Vaultのトークンは親子関係を持ちます。親トークンが無効化されると、子トークンも無効化されます。

```bash
# 親子関係のないトークン（orphan）を作成
vault token create -orphan -policy="myapp-readonly"
```

---

## 8. クリーンアップ

### 学習後の片付け

```bash
# rootトークンに戻す
export VAULT_TOKEN='root'

# シークレットの削除
vault kv metadata delete secret/myapp/config

# Policyの削除
vault policy delete myapp-readonly
vault policy delete myapp-admin

# AppRoleの削除
vault delete auth/approle/role/myapp-reader
vault delete auth/approle/role/myapp-writer

# AppRole認証を無効化
vault auth disable approle

# Vaultサーバーの停止
pkill -f "vault server"
```

---

## 付録: よく使うコマンド一覧

### シークレット操作
```bash
vault kv put secret/path key=value      # 書き込み
vault kv get secret/path                # 読み取り
vault kv get -field=key secret/path     # 特定フィールド
vault kv list secret/                   # 一覧
vault kv delete secret/path             # 削除
```

### Policy操作
```bash
vault policy write <name> <file>        # 作成
vault policy list                       # 一覧
vault policy read <name>                # 確認
vault policy delete <name>              # 削除
```

### AppRole操作
```bash
vault auth enable approle                              # 有効化
vault write auth/approle/role/<name> token_policies=<p> # ロール作成
vault read auth/approle/role/<name>/role-id           # role_id取得
vault write -f auth/approle/role/<name>/secret-id     # secret_id生成
vault write auth/approle/login role_id=x secret_id=y  # ログイン
vault delete auth/approle/role/<name>                 # ロール削除
```

### Token操作
```bash
vault token create -policy=<p> -ttl=1h  # 作成
vault token lookup                       # 確認
vault token renew                        # 更新
vault token revoke <token>               # 無効化
```

---

## トラブルシューティング

### "permission denied" エラー
- トークンに適切なPolicyが付与されているか確認
- Policyのパスが正しいか確認（`secret/data/`と`secret/`の違いに注意）

### "Vault is sealed" エラー
- 開発モード（`-dev`）で起動しているか確認
- 本番モードの場合は`vault operator unseal`でアンシール

### 接続できない
- `VAULT_ADDR`が正しく設定されているか確認
- Vaultサーバーが起動しているか確認: `ps aux | grep vault`

### AppRoleログインで "no handler for route" または 404 エラー

**症状：**
```bash
vault write auth/approle/login role_id=... secret_id=...
# Error: no handler for route "auth/approle/login"
```

**原因：**
AppRoleがカスタムパスでマウントされている可能性があります。企業環境では `approle` ではなく `apps` などの独自パスが使われていることがあります。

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
curl -X POST https://<vault-server>:8200/v1/auth/approle/login ...

# カスタムパス "apps" の場合
curl -X POST https://<vault-server>:8200/v1/auth/apps/login ...
