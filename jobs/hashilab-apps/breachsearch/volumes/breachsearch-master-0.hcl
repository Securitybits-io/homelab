plugin_id = "nfs"
type      = "csi"
id        = "breachsearch-master[0]"
name      = "breachsearch-master-0"
capability {
  access_mode     = "multi-node-multi-writer"
  attachment_mode = "file-system"
}
context {
  server = "10.0.11.241"
  share  = "/Securitybits.Systems/Elasticsearch/data/master-0"
}
mount_options {
  fs_type     = "nfs"
  mount_flags = ["hard", "nfsvers=4.1"]
}
