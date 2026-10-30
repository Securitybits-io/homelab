plugin_id = "nfs"
type      = "csi"
id        = "breachsearch-import"
name      = "breachsearch-import"
capability {
  access_mode     = "multi-node-multi-writer"
  attachment_mode = "file-system"
}
context {
  server = "10.0.11.241"
  share  = "/Securitybits.Archive/Databases/filebeat-import"
}
mount_options {
  fs_type     = "nfs"
  mount_flags = ["hard", "nfsvers=4.1"]
}
