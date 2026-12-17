plugin_id = "nfs"
type      = "csi"
id        = "breachsearch-backups"
name      = "breachsearch-backups"
capability {
  access_mode     = "multi-node-multi-writer"
  attachment_mode = "file-system"
}
context {
  server = "10.0.11.241"
  share  = "/Securitybits.Systems/Elasticsearch/data/snapshots"
}
mount_options {
  fs_type     = "nfs"
  mount_flags = ["hard", "nfsvers=4.1"]
}
