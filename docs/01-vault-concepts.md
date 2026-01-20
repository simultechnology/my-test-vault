# Vault の基本概念

Vaultには複数の概念が登場します。実際に操作する前に、全体像を理解しておきましょう。

## 目次

1. [全体像](#全体像)
2. [各概念の説明](#各概念の説明)
3. [概念の関係図](#概念の関係図)
4. [具体例で理解する](#具体例で理解する)
5. [よくある間違い](#よくある間違い)

---

## 全体像

Vaultを「会社の金庫」に例えると、各概念は以下のように対応します。

```
┌──────────────────────────────────────────────────────────────────┐
│                          Vault（金庫）                            │
│                                                                  │
│  ┌─────────────────┐    ┌─────────────────┐                     │
│  │  Secrets Engine │    │  Secrets Engine │                     │
│  │  (secret/)      │    │  (database/)    │                     │
│  │                 │    │                 │                     │
│  │  myapp/config   │    │  mysql/creds    │  ← 金庫の中身       │
│  │  myapp/api-key  │    │                 │    (シークレット)    │
│  └─────────────────┘    └─────────────────┘                     │
└──────────────────────────────────────────────────────────────────┘
          ↑
          │ アクセス
          │
┌─────────┴─────────┐
│      Token        │  ← 「入館証」（これがないと入れない）
│   (認証の証明)     │
└─────────┬─────────┘
          │ 付与される権限
          ↓
┌───────────────────┐
│      Policy       │  ← 「権限ルール」（何ができるかの定義）
│  (myapp-readonly) │
│                   │
│  secret/myapp/* → read OK, write NG
└───────────────────┘
```

---

## 各概念の説明

### Token（トークン）

**会社に例えると：入館証・社員証**

- Vaultにアクセスするための「認証の証明」
- すべてのVault操作にはTokenが必要
- Tokenには有効期限（TTL）がある
- Tokenには1つ以上のPolicyが紐づく

```bash
# 例：Tokenの確認
vault token lookup
```

#### Tokenの種類：Service Token と Batch Token

Vaultには2種類のTokenがあります。

| 項目 | Service Token | Batch Token |
|------|--------------|-------------|
| **プレフィックス** | `hvs.` | `hvb.` |
| **永続化** | ストレージに保存 | メモリのみ（保存されない） |
| **更新（renew）** | 可能 | 不可 |
| **子Token作成** | 可能 | 不可 |
| **revoke** | 可能 | 不可（TTL切れを待つ） |
| **パフォーマンス** | 通常 | 高速（ストレージI/Oなし） |

**使い分けの目安：**

```
Service Token（デフォルト）
  └─ 長時間動くアプリ、Token更新が必要な場合

Batch Token
  └─ Lambda/短命コンテナ、大量リクエスト、高パフォーマンス要件
```

**作成方法：**

```bash
# Service Token（デフォルト）
vault token create -policy=myapp-readonly

# Batch Token
vault token create -type=batch -policy=myapp-readonly -ttl=1h
```

**AppRoleでBatch Tokenを発行する設定：**

```bash
vault write auth/apps/role/myapp-reader \
    token_policies="myapp-readonly" \
    token_type="batch" \
    token_ttl=1h
```

---

### Policy（ポリシー）

**会社に例えると：権限規定書**

- 「何に対して」「どんな操作ができるか」を定義するルール
- HCL形式で記述
- Token に付与されて初めて効力を持つ

```hcl
# 例：myapp-readonly.hcl
path "secret/data/myapp/*" {
  capabilities = ["read", "list"]  # 読み取りと一覧のみ許可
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
| `deny` | 明示的に拒否 |

---

### Auth Method（認証方式）

**会社に例えると：入館証の発行方法**

- Tokenを取得するための「認証の仕組み」
- 複数の方式がある（AppRole、LDAP、GitHub、AWS IAMなど）
- 用途に応じて使い分ける

| Auth Method | 用途 |
|-------------|------|
| Token | 直接Tokenを指定（開発・テスト向け） |
| AppRole | アプリケーション向け |
| LDAP | 社内ディレクトリ連携 |
| GitHub | GitHub認証 |
| AWS IAM | AWSリソースからの認証 |

---

### AppRole（アップロール）

**会社に例えると：アプリ専用の入館証発行窓口**

- Auth Methodの一種
- アプリケーション向けの認証方式
- `role_id` と `secret_id` の2つを使って認証

| 項目 | 説明 | 例え |
|------|------|------|
| `role_id` | ロールの識別子（固定値） | 社員番号 |
| `secret_id` | 一時的な認証情報（使い捨て可） | ワンタイムパスワード |

```bash
# AppRoleでのログイン
vault write auth/apps/login \
    role_id="xxx" \
    secret_id="yyy"
```

---

### Role（ロール）

**会社に例えると：役職・ポジション**

- 「この役職の人には、このPolicyを与える」という紐付け
- Auth Method内で定義される
- AppRoleの場合は「AppRole内のRole」という意味

```bash
# 例：myapp-reader ロールを作成し、myapp-readonly ポリシーを付与
vault write auth/apps/role/myapp-reader \
    token_policies="myapp-readonly"
```

---

## 概念の関係図

```
[認証方法]          [役職定義]           [権限ルール]        [金庫の中身]

Auth Method        Role               Policy            Secret
(AppRole)     →    (myapp-reader) →   (myapp-readonly) → (secret/myapp/*)

「どうやって        「どのPolicyを       「何ができるか」    「実際のデータ」
 ログインするか」     付与するか」
```

### 詳細な流れ

```
1. 管理者がPolicyを作成
   ┌─────────────────────────────────────┐
   │ Policy: myapp-readonly             │
   │ ・secret/data/myapp/* → read, list │
   └─────────────────────────────────────┘
                    ↓ 参照

2. 管理者がRoleを作成（Policyを紐付け）
   ┌─────────────────────────────────────┐
   │ Role: myapp-reader                 │
   │ ・token_policies = "myapp-readonly"│
   └─────────────────────────────────────┘
                    ↓ ログイン時に使用

3. アプリがAppRoleでログイン
   ┌─────────────────────────────────────┐
   │ role_id + secret_id                │
   │         ↓                          │
   │ Token発行（myapp-readonly権限付き） │
   └─────────────────────────────────────┘
                    ↓ Tokenでアクセス

4. アプリがシークレットを取得
   ┌─────────────────────────────────────┐
   │ vault kv get secret/myapp/config   │
   │ → Tokenの権限でアクセス可否判定      │
   └─────────────────────────────────────┘
```

---

## 具体例で理解する

### シナリオ：Webアプリがデータベース接続情報を取得したい

**1. 管理者：Policyを作成**
```bash
# myapp-readonly.hcl
path "secret/data/myapp/*" {
  capabilities = ["read", "list"]
}

vault policy write myapp-readonly myapp-readonly.hcl
```

**2. 管理者：Roleを作成**
```bash
vault write auth/apps/role/myapp-reader \
    token_policies="myapp-readonly" \
    token_ttl=1h
```

**3. 管理者：role_idをアプリに渡す**
```bash
vault read auth/apps/role/myapp-reader/role-id
# → role_id: abc-123-def
```

**4. デプロイ時：secret_idを生成してアプリに渡す**
```bash
vault write -f auth/apps/role/myapp-reader/secret-id
# → secret_id: xyz-789-uvw
```

**5. アプリ：ログインしてTokenを取得**
```bash
vault write auth/apps/login \
    role_id="abc-123-def" \
    secret_id="xyz-789-uvw"
# → token: hvs.CAESI...
```

**6. アプリ：Tokenでシークレットを取得**
```bash
VAULT_TOKEN="hvs.CAESI..." vault kv get secret/myapp/config
# → username: admin, password: secret123
```

---

## よくある間違い

### 1. Policyを作る前にRoleを作成してしまう

```bash
# NG: myapp-readonly ポリシーがまだ存在しない
vault write auth/apps/role/myapp-reader \
    token_policies="myapp-readonly"
# → エラーにならないが、ログイン後に403エラー
```

**正しい順序：**
```bash
# 1. まずPolicyを作成
vault policy write myapp-readonly myapp-readonly.hcl

# 2. その後Roleを作成
vault write auth/apps/role/myapp-reader \
    token_policies="myapp-readonly"
```

### 2. マウントパスを確認していない

環境によって、AppRoleのマウントパスが異なる場合があります。このドキュメントでは `apps` パスを使用しています。

```bash
# このドキュメントで使用しているパス
vault write auth/apps/login ...

# デフォルトパス（approle）の場合
vault write auth/approle/login ...
```

**確認方法：**
```bash
vault auth list
```

### 3. 開発モードでデータが消える

`vault server -dev` で起動した場合、Vaultを再起動するとすべてのデータ（Policy、Role、シークレット）が消えます。

**対策：**
- 学習用と割り切る
- または、ファイルストレージを使用する本番構成で起動

---

## 次のステップ

概念を理解したら、実際に手を動かしてみましょう。

→ [02-vault-hands-on-guide.md](./02-vault-hands-on-guide.md)
