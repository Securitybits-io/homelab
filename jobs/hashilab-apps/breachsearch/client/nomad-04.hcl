# Merge into the existing Nomad client configuration; do not replace it.
client {
  host_volume "elasticsearch-data" {
    path = "/mnt/elasticsearch"
    read_only = false
  }
}
