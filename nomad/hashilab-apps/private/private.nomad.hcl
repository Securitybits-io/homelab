job "private" {
  datacenters = ["*"]
  type        = "service"

  group "stash" {
    count = 1

    constraint {
      attribute = "${attr.unique.hostname}"
      operator  = "="
      value     = "nomad-03"
    }

    shutdown_delay = "10s"

    network {
      port "stash" {
        to = 9999
      }
    }

    service {
      name     = "stash"
      port     = "stash"
      provider = "consul"

      check {
        name     = "stash"
        type     = "tcp"
        port     = "stash"
        interval = "30s"
        timeout  = "2s"
      }

      tags = [
        "traefik.enable=true",
        "traefik.http.routers.stash.rule=Host(`private.securitybits.io`)",
        "traefik.http.routers.stash.entrypoints=websecure",
        "traefik.http.routers.stash.tls.certresolver=letsencrypt",
        "traefik.http.routers.stash.middlewares=ip-whitelist@file",
      ]

      canary_tags = [
        "traefik.enable=false",
      ]
    }

    update {
      max_parallel      = 1
      min_healthy_time  = "10s"
      healthy_deadline  = "5m"
      progress_deadline = "10m"
      health_check      = "checks"
      auto_revert       = true
    }

    task "stash" {
      driver = "docker"

      config {
        image              = "stashapp/stash:${STASH_IMAGE_TAG}"
        image_pull_timeout = "15m"
        force_pull         = false
        ports              = ["stash"]

        mount {
          type     = "bind"
          target   = "/data"
          source   = "/docker/data/stash"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/root/.stash"
          source   = "/docker/conf/stash"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/metadata"
          source   = "/docker/data/stash/metadata"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/cache"
          source   = "/docker/data/stash/cache"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/blobs"
          source   = "/docker/data/stash/blobs"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/generated"
          source   = "/docker/data/stash/generated"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/etc/localtime"
          source   = "/etc/localtime"
          readonly = true
        }
      }

      env {
        STASH_STASH     = "/data/"
        STASH_GENERATED = "/generated/"
        STASH_METADATA  = "/metadata/"
        STASH_CACHE     = "/cache/"
        STASH_PORT      = "9999"
      }

      template {
        data = <<-EOH
        {{- with nomadVar "nomad/jobs/private/env" }}
        STASH_IMAGE_TAG="{{ .STASH_IMAGE_TAG }}"
        {{- end }}
        EOH

        destination = "local/.env"
        env         = true
      }

      resources {
        cpu    = 1000
        memory = 2048
      }

      restart {
        interval = "12h"
        attempts = 720
        delay    = "60s"
        mode     = "delay"
      }

      kill_timeout = "20s"
    }
  }

  group "transmission-openvpn" {
    count = 1

    constraint {
      attribute = "${attr.unique.hostname}"
      operator  = "="
      value     = "nomad-02"
    }

    shutdown_delay = "10s"

    network {
      port "http" {
        to = 9091
      }
    }

    service {
      name     = "private-transmission"
      port     = "http"
      provider = "consul"

      check {
        name     = "private-transmission"
        type     = "tcp"
        port     = "http"
        interval = "30s"
        timeout  = "2s"
      }

      tags = [
        "traefik.enable=true",
        "traefik.http.routers.private-transmission.rule=Host(`private-transmission.securitybits.io`)",
        "traefik.http.routers.private-transmission.entrypoints=websecure",
        "traefik.http.routers.private-transmission.tls.certresolver=letsencrypt",
        "traefik.http.routers.private-transmission.middlewares=ip-whitelist@file",
      ]

      canary_tags = [
        "traefik.enable=false",
      ]
    }

    update {
      max_parallel      = 1
      min_healthy_time  = "10s"
      healthy_deadline  = "5m"
      progress_deadline = "10m"
      health_check      = "checks"
      auto_revert       = true
    }

    task "transmission-openvpn" {
      driver = "docker"

      config {
        image              = "haugene/transmission-openvpn:${TRANSMISSION_IMAGE_TAG}"
        image_pull_timeout = "15m"
        force_pull         = false
        ports              = ["http"]
        cap_add            = ["NET_ADMIN"]
        volumes            = [
          "local/vpn:/etc/openvpn/custom",
        ]

        mount {
          type     = "bind"
          target   = "/data"
          source   = "/docker/conf/transmission-openvpn"
          readonly = false
        }

        mount {
          type     = "bind"
          target   = "/downloads"
          source   = "/docker/data/stash/downloads"
          readonly = false
        }
      }

      env {
        TZ                               = "Europe/Stockholm"
        OPENVPN_PROVIDER                 = "custom"
        OPENVPN_CONFIG                   = "airvpn"
        LOCAL_NETWORK                    = "10.0.0.0/16"
        TRANSMISSION_WEB_UI              = "flood-for-transmission"
        TRANSMISSION_PREALLOCATION       = "1"
        TRANSMISSION_RATIO_LIMIT         = "2"
        TRANSMISSION_RATIO_LIMIT_ENABLED = "true"
        TRANSMISSION_DOWNLOAD_QUEUE_SIZE = "200"
        TRANSMISSION_PEER_PORT           = "60074"
        TRANSMISSION_DOWNLOAD_DIR        = "/downloads/complete"
        TRANSMISSION_INCOMPLETE_DIR      = "/downloads/incomplete"
      }

      template {
        data = <<-EOH
        {{- with nomadVar "nomad/jobs/private/env" }}
        TRANSMISSION_IMAGE_TAG="{{ .TRANSMISSION_IMAGE_TAG }}"
        {{- end }}
        EOH

        destination = "local/.env"
        env         = true
      }

      template {
        data = <<-EOF
          {{- with nomadVar "nomad/jobs/private/secrets" -}}
          {{ base64Decode .OPENVPN_FILE.Value }}
          {{- end }}
        EOF

        destination = "local/vpn/airvpn.ovpn"
        change_mode = "restart"
        env         = false
      }

      template {
        data = <<-EOH
        {{- with nomadVar "nomad/jobs/private/secrets" }}
        OPENVPN_USERNAME={{ .OPENVPN_USER }}
        OPENVPN_PASSWORD={{ .OPENVPN_PASS }}
        {{- end }}
        EOH

        destination = "secrets/openvpn_creds.env"
        change_mode = "noop"
        env         = true
      }

      resources {
        cpu    = 500
        memory = 1024
      }

      restart {
        interval = "12h"
        attempts = 720
        delay    = "60s"
        mode     = "delay"
      }

      kill_timeout = "20s"
    }
  }
}
