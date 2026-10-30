job "breachsearch-data" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "service"
  group "data" {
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
      attribute = "${node.unique.name}"
      value     = "nomad-04"
    }
    network {
      mode = "bridge"
      port "transport" {
        to = 9300
      }
    }
    volume "data" {
      type      = "host"
      source    = "elasticsearch-data"
      read_only = false
    }
    volume "backups" {
      type            = "csi"
      source          = "breachsearch-backups"
      read_only       = false
      access_mode     = "multi-node-multi-writer"
      attachment_mode = "file-system"
    }
    service {
      name         = "breachsearch-data-transport"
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
    service {
      name     = "breachsearch-api"
      provider = "consul"
      port     = "9200"
      connect {
        sidecar_service {
          proxy {
            local_service_address = "127.0.0.1"
            local_service_port    = 9200
          }
        }
        sidecar_task {
          resources {
            cpu    = 100
            memory = 128
          }
        }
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
        ES_ROLE           = "data"
        ES_ROLES          = "data, ingest"
        ES_DATA           = "/mnt/elasticsearch/data-${NOMAD_ALLOC_INDEX}"
        ES_JAVA_OPTS      = "-Xms3g -Xmx3g"
        INITIAL_BOOTSTRAP = "false"
      }
      resources {
        cpu    = 2000
        memory = 6144
      }
      template {
        destination = "secrets/runtime.env"
        env         = true
        change_mode = "noop"
        data        = <<-EOF
{{ with nomadVar "nomad/jobs/breachsearch-data/env" }}
IMAGE_TAG={{ .IMAGE_TAG | toJSON }}
{{ end }}
EOF
      }
      volume_mount {
        volume      = "data"
        destination = "/mnt/elasticsearch"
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
