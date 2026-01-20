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
