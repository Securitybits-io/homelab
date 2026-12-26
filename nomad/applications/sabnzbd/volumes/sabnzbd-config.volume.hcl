plugin_id = "nfs"
type      = "csi"
id        = "sabnzbd-config"
name      = "SABnzbd Config"
capability {
  access_mode     = "single-node-writer"
  attachment_mode = "file-system"
}
context {
  server = "10.0.11.241"
  share  = "/Securitybits.Systems/Sabnzbd"
  subDir = "config"
}
mount_options {
  fs_type     = "nfs"
  mount_flags = ["hard", "nfsvers=4.1"]
}
