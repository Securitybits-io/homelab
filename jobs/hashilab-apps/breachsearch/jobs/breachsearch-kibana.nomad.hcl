job "breachsearch-kibana" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "service"
  group "kibana" {
    count = 1
    update {
      max_parallel      = 1
      canary            = 0
      min_healthy_time  = "15s"
      healthy_deadline  = "10m"
      progress_deadline = "20m"
    }
    network {
      mode = "bridge"
      port "http" { to = 5601 }
    }
    service {
      name     = "breachsearch-kibana-client"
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
    service {
      name         = "breachsearch-kibana"
      provider     = "consul"
      port         = "http"
      address_mode = "host"
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.kibana.rule=Host(`kibana.securitybits.io`)",
        "traefik.http.routers.kibana.entrypoints=websecure",
        "traefik.http.routers.kibana.tls.certresolver=letsencrypt",
        "traefik.http.routers.kibana.middlewares=ip-whitelist@file",
      ]
      check {
        type     = "http"
        path     = "/api/status"
        interval = "15s"
        timeout  = "5s"
      }
    }
    task "kibana" {
      driver = "docker"
      config {
        image   = "docker.elastic.co/kibana/kibana:${IMAGE_TAG}"
        volumes = ["local/kibana.yml:/usr/share/kibana/config/kibana.yml:ro"]
      }
      resources {
        cpu    = 1000
        memory = 3072
      }
      template {
        destination = "secrets/runtime.env"
        env         = true
        change_mode = "noop"
        data        = <<-EOF
{{ with nomadVar "nomad/jobs/breachsearch-kibana/env" }}
IMAGE_TAG={{ .IMAGE_TAG | toJSON }}
{{ end }}
EOF
      }
      template {
        destination = "local/kibana.yml"
        data        = file("templates/kibana.yml")
        change_mode = "noop"
      }
    }
  }
}
