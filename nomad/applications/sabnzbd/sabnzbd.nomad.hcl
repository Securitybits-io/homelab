job "sabnzbd" {
  datacenters = ["*"]
  type        = "service"

  group "sabnzbd" {
    count = 1
    
    constraint {
      attribute = "${meta.node_roles}"
      operator  = "set_contains"
      value     = "backend"
    }
    
    affinity {
      attribute = "${attr.unique.hostname}"
      value     = "nomad-02"
      weight    = 100
    }
    
    update {
      max_parallel      = 1
      canary            = 0
      min_healthy_time  = "15s"
      healthy_deadline  = "5m"
      progress_deadline = "10m"
      auto_revert       = false
    }
    
    disconnect {
      replace = false
    }
    
    restart {
      attempts = 3
      interval = "15m"
      delay    = "30s"
      mode     = "fail"
    }
    
    reschedule {
      delay          = "1m"
      delay_function = "exponential"
      max_delay      = "15m"
      unlimited      = true
    }
    
    network {
      mode = "bridge"
      port "http" { to = 8080 }
    }
    
    volume "config" {
      type            = "csi"
      source          = "sabnzbd-config"
      access_mode     = "single-node-writer"
      attachment_mode = "file-system"
    }
    
    service {
      name     = "sabnzbd"
      provider = "consul"
      port     = "http"
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.sabnzbd.rule=Host(`sabnzbd.securitybits.io`)",
        "traefik.http.routers.sabnzbd.entrypoints=websecure",
        "traefik.http.routers.sabnzbd.tls.certresolver=letsencrypt",
        "traefik.http.routers.sabnzbd.middlewares=ip-whitelist@file",
      ]
      
      check {
        name     = "sabnzbd-listener"
        type     = "tcp"
        interval = "15s"
        timeout  = "3s"
      }
    }

    task "sabnzbd" {
      driver         = "docker"
      kill_timeout   = "30s"
      shutdown_delay = "5s"
      config {
        image   = "linuxserver/sabnzbd:${IMAGE_TAG}"
        ports   = ["http"]
        volumes = ["secrets/sabnzbd.ini:/config/sabnzbd.ini"]
        # Mount the same download root as Transmission; SAB uses separate subdirectories.
        mount {
          target = "/downloads"
          source = "sabnzbd-downloads"
          volume_options {
            no_copy = false
            driver_config {
              name = "local"
              options {
                type   = "cifs"
                device = "//10.0.11.241/PlexMedia/Downloads"
                o      = "rw,vers=3.0,dir_mode=0777,file_mode=0777,username=guest,password=\"\""
              }
            }
          }
        }
      }
      
      env {
        PUID = "1000"
        PGID = "1000"
        TZ   = "Europe/Stockholm"
      }
      
      resources {
        cpu    = 1000
        memory = 2048
      }
      
      logs {
        max_files     = 3
        max_file_size = 10
      }
      
      volume_mount {
        volume      = "config"
        destination = "/config"
      }
      
      template {
        destination = "local/.env"
        env         = true
        change_mode = "restart"
        data        = <<-EOF
        {{- with nomadVar "nomad/jobs/sabnzbd/env" }}
        IMAGE_TAG={{ .IMAGE_TAG | toJSON }}
        {{ end }}
        EOF
      }

      template {
        destination = "secrets/sabnzbd.ini"
        perms       = "0600"
        uid         = 1000
        gid         = 1000
        change_mode = "noop"
        once        = true
        data        = file("templates/sabnzbd.ini.ctmpl")
      }
    }
  }
}
