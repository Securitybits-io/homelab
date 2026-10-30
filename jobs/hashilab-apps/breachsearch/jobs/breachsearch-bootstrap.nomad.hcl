job "breachsearch-bootstrap" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "batch"
  parameterized {
    payload = "forbidden"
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
      name     = "breachsearch-bootstrap"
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
    task "run" {
      template {
        destination = "local/bootstrap.curl"
        data        = file("templates/bootstrap.curl")
        change_mode = "noop"
      }
      template {
        destination = "local/index-template.json"
        data        = file("templates/index-template.json")
        change_mode = "noop"
      }
      template {
        destination = "local/snapshot-repository.json"
        data        = file("templates/snapshot-repository.json")
        change_mode = "noop"
      }
      template {
        destination = "local/snapshot-policy.json"
        data        = file("templates/snapshot-policy.json")
        change_mode = "noop"
      }
      driver       = "docker"
      user         = "1000:0"
      kill_timeout = "120s"
      config {
        image = "${IMAGE}"
        args  = ["--fail-early", "--config", "/local/bootstrap.curl"]
      }
      resources {
        cpu    = 100
        memory = 128
      }
      template {
        destination = "secrets/runtime.env"
        env         = true
        change_mode = "noop"
        data        = <<-EOF
{{ with nomadVar "nomad/jobs/breachsearch-bootstrap/env" }}
IMAGE={{ .IMAGE | toJSON }}
{{ end }}
EOF
      }
    }
  }
}
