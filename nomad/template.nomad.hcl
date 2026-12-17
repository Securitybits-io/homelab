# Baseline for a stateless HTTP service using Consul and Traefik.
# Rename "template" and its hostname, then adapt the image, port, health path,
# user, filesystem permissions, and resources to the application.
job "template" {
  datacenters = ["*"]
  namespace   = "default"
  type        = "service"

  group "template" {
    count = 1

    constraint {
      attribute = "${meta.node_roles}"
      operator  = "set_contains_any"
      value     = "web"
    }

    # Let Consul and Traefik remove the endpoint before signalling the task.
    shutdown_delay = "10s"

    update {
      max_parallel      = 1
      health_check      = "checks"
      min_healthy_time  = "30s"
      healthy_deadline  = "15m"
      progress_deadline = "20m"
      auto_revert       = true

      # A singleton can briefly go offline during replacement. Canary replicas
      # require spare capacity and an application that supports concurrent copies.
      canary       = 0
      auto_promote = false
    }

    migrate {
      max_parallel     = 1
      health_check     = "checks"
      min_healthy_time = "30s"
      healthy_deadline = "15m"
    }

    restart {
      attempts = 3
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    reschedule {
      delay          = "30s"
      delay_function = "exponential"
      max_delay      = "15m"
      unlimited      = true
    }

    network {
      mode = "bridge"

      port "http" {
        to = 8080
      }
    }

    ephemeral_disk {
      size = 128
    }

    # Optional: register the CSI volume before enabling this and volume_mount.
    # Stateful apps also need storage-specific placement and update policies.
    # volume "template-data" {
    #   type            = "csi"
    #   source          = "template-data"
    #   access_mode     = "single-node-writer"
    #   attachment_mode = "file-system"
    #   read_only       = false
    # }

    service {
      name         = "template"
      port         = "http"
      provider     = "consul"
      task         = "template"
      address_mode = "host"

      tags = [
        "traefik.enable=true",
        "traefik.http.routers.template.rule=Host(`template.securitybits.io`)",
        "traefik.http.routers.template.entrypoints=websecure",
        "traefik.http.routers.template.tls.certresolver=letsencrypt",
        "traefik.http.routers.template.middlewares=ip-whitelist@file",
      ]

      canary_tags = [
        "traefik.enable=false",
      ]

      check {
        name     = "http-health"
        type     = "http"
        port     = "http"
        path     = "/health"
        interval = "10s"
        timeout  = "2s"

        # Use an application-local liveness endpoint to avoid restart cascades
        # when an external dependency is temporarily unavailable.
        check_restart {
          limit           = 3
          grace           = "60s"
          ignore_warnings = true
        }
      }
    }

    task "template" {
      driver = "docker"
      user   = "65532:65532"

      # Drain the service during task-only restarts as well as group shutdowns.
      shutdown_delay = "10s"
      kill_signal    = "SIGTERM"
      kill_timeout   = "30s"

      config {
        image              = "traefik/whoami:v1.11.0"
        args               = ["--port=8080", "--name=template"]
        ports              = ["http"]
        force_pull         = false
        image_pull_timeout = "10m"
        readonly_rootfs    = true
        cap_drop           = ["ALL"]
        security_opt       = ["no-new-privileges:true"]
      }

      env {
        TZ = "Europe/Stockholm"
      }

      # Optional Nomad Variables: create this path before enabling the block.
      # Quote values for env-file parsing and restart when credentials change.
      # template {
      #   data = <<-EOH
      #   {{- with nomadVar "nomad/jobs/template/secrets" }}
      #   API_KEY={{ .API_KEY | toJSON }}
      #   {{- end }}
      #   EOH
      #   destination          = "secrets/creds.env"
      #   perms                = "0400"
      #   env                  = true
      #   error_on_missing_key = true
      #   change_mode          = "restart"
      #   splay                = "10s"
      # }

      # volume_mount {
      #   volume      = "template-data"
      #   destination = "/data"
      #   read_only   = false
      # }

      # These limits fit the example server; size them for the real application.
      resources {
        cpu    = 100
        memory = 128
      }

      logs {
        max_files     = 3
        max_file_size = 10
      }
    }
  }
}
