# HashiCorp Vault 学習ガイド

このディレクトリには、HashiCorp Vaultを学習するためのドキュメントが含まれています。

## 学習の進め方

以下の順序で進めることをお勧めします。

### 1. 概念を理解する

**[01-vault-concepts.md](./01-vault-concepts.md)**

Vaultの基本概念（Token、Policy、Auth Method、AppRole、Role）を理解します。
実際に手を動かす前に、全体像を把握しておくと混乱しにくくなります。

### 2. ハンズオンで実践する

**[02-vault-hands-on-guide.md](./02-vault-hands-on-guide.md)**

ローカル環境でVaultを起動し、以下の操作を実際に体験します：

- Vaultサーバーの起動
- Web UIでのログイン
- シークレットの読み書き
- Policyの作成・管理
- AppRole認証の設定
- Token管理

### 3. 困ったときに参照する

**[03-vault-troubleshooting.md](./03-vault-troubleshooting.md)**

よくあるエラーとその解決方法をまとめています。

---

## クイックスタート

```bash
# 1. Vaultサーバーを起動
./scripts/start_vault.sh

# 2. 環境変数を設定
source setup_env.sh

# 3. 動作確認
vault status
```

## ディレクトリ構成

```
my-test-vault/
├── docs/                      # ドキュメント
│   ├── README.md              # この文書
│   ├── 01-vault-concepts.md   # 概念説明
│   ├── 02-vault-hands-on-guide.md  # ハンズオン手順
│   └── 03-vault-troubleshooting.md # トラブルシューティング
├── policies/                  # Policyファイル（HCL）
│   ├── myapp-readonly.hcl
│   └── myapp-admin.hcl
├── scripts/                   # ヘルパースクリプト
│   └── start_vault.sh
└── setup_env.sh              # 環境変数設定
```

## 前提条件

- HashiCorp Vault がインストールされていること
- macOS / Linux 環境

```bash
# インストール確認
vault version
```
