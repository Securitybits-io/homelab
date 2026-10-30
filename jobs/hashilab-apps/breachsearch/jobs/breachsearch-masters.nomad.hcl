variable "initial_bootstrap" {
  type    = bool
  default = false
}
job "breachsearch-masters" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "service"
  group "masters" {
    count = 3
    update {
      max_parallel      = 1
      canary            = 0
      min_healthy_time  = "30s"
      healthy_deadline  = "10m"
      progress_deadline = "20m"
      auto_revert       = false
    }
    disconnect {
      replace = false
    }
    constraint {
      distinct_hosts = true
    }
    network {
      mode = "bridge"
      port "transport" {
        to = 9300
      }
    }
    volume "data" {
      type            = "csi"
      source          = "breachsearch-master"
      read_only       = false
      access_mode     = "multi-node-multi-writer"
      attachment_mode = "file-system"
      per_alloc       = true
    }
    volume "backups" {
      type            = "csi"
      source          = "breachsearch-backups"
      read_only       = false
      access_mode     = "multi-node-multi-writer"
      attachment_mode = "file-system"
    }
    service {
      name         = "breachsearch-master-transport"
      provider     = "consul"
      port         = "transport"
      address_mode = "host"
      check {
        type     = "tcp"
        port     = "transport"
        interval = "10s"
        timeout  = "2s"
      }
    }
    task "elasticsearch" {
      driver       = "docker"
      user         = "1000:0"
      kill_timeout = "120s"
      config {
        image   = "docker.elastic.co/elasticsearch/elasticsearch:${IMAGE_TAG}"
        volumes = ["local/elasticsearch.yml:/usr/share/elasticsearch/config/elasticsearch.yml:ro"]
      }
      env {
        ES_ROLE           = "master"
        ES_ROLES          = "master"
        ES_DATA           = "/mnt/es-state"
        ES_JAVA_OPTS      = "-Xms1g -Xmx1g"
        INITIAL_BOOTSTRAP = var.initial_bootstrap ? "true" : "false"
      }
      resources {
        cpu    = 1000
        memory = 2048
      }
      template {
        destination = "secrets/runtime.env"
        env         = true
        change_mode = "noop"
        data        = <<-EOF
{{ with nomadVar "nomad/jobs/breachsearch-masters/env" }}
IMAGE_TAG={{ .IMAGE_TAG | toJSON }}
{{ end }}
EOF
      }
      volume_mount {
        volume      = "data"
        destination = "/mnt/es-state"
        read_only   = false
      }
      volume_mount {
        volume      = "backups"
        destination = "/mnt/elasticsearch-backups"
        read_only   = false
      }
      template {
        destination = "local/elasticsearch.yml"
        data        = file("templates/es.yml.tpl")
        change_mode = "noop"
      }
    }
  }
}
