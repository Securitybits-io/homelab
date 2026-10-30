job "breachsearch-filebeat" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "batch"
  parameterized {
    payload       = "forbidden"
  }
  group "run" {
    count = 1
    restart {
      attempts = 0
      mode     = "fail"
    }
    reschedule {
      attempts  = 0
      unlimited = false
    }
    disconnect {
      replace = false
    }
    network { mode = "bridge" }
    ephemeral_disk { size = 1024 }
    service {
      name     = "breachsearch-filebeat"
      provider = "consul"
      port     = "9999"
      connect {
        sidecar_service {
          proxy {
            upstreams {
              destination_name = "breachsearch-api"
              local_bind_port  = 19200
            }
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
    volume "imports" {
      type            = "csi"
      source          = "breachsearch-import"
      read_only       = false
      access_mode     = "multi-node-multi-writer"
      attachment_mode = "file-system"
    }
    volume "state" {
      type            = "csi"
      source          = "breachsearch-filebeat-state"
      read_only       = false
      access_mode     = "multi-node-multi-writer"
      attachment_mode = "file-system"
    }
    task "run" {
      template {
        destination = "local/filebeat.yml"
        data        = file("templates/filebeat.yml.tpl")
        change_mode = "noop"
      }
      driver       = "docker"
      user         = "1000:0"
      kill_timeout = "120s"
      config {
        image = "docker.elastic.co/beats/filebeat:${IMAGE_TAG}"
        args  = ["-e", "--strict.perms=false", "-c", "/local/filebeat.yml"]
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
{{ with nomadVar "nomad/jobs/breachsearch-filebeat/env" }}
IMAGE_TAG={{ .IMAGE_TAG | toJSON }}
{{ end }}
EOF
      }
      volume_mount {
        volume      = "imports"
        destination = "/imports"
        read_only   = false
      }
      volume_mount {
        volume      = "state"
        destination = "/state"
        read_only   = false
      }
    }
  }
}
