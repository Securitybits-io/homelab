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
        data        = <<-EOF
[misc]
host = 0.0.0.0
port = 8080
auto_browser = 0
inet_exposure = 5
enable_https = 0
config_lock = 0
download_dir = /downloads/incomplete-newsnet
complete_dir = /downloads/complete
admin_dir = /config/admin
log_dir = /config/logs
backup_dir = /config/backups
nzb_backup_dir = /config/nzb-backup
download_free = 20G
complete_free = 20G
direct_unpack = 0
pause_on_post_processing = 1
cache_limit = 256M
sanitize_safe = 1
helpful_warnings = 0
{{ with nomadVar "nomad/jobs/sabnzbd/env" }}
host_whitelist = {{ .SAB_HOSTNAME }}, sabnzbd.service.consul, localhost
{{ end }}
{{ with nomadVar "nomad/jobs/sabnzbd/secrets" }}
username = '''{{ .SAB_USER }}'''
password = '''{{ .SAB_PASS }}'''
api_key = '''{{ .SAB_API_KEY }}'''

[servers]
[[eweka]]
displayname = Eweka
host = news.eweka.nl
port = 563
username = '''{{ .EWEKA_USER }}'''
password = '''{{ .EWEKA_PASS }}'''
{{ end }}
{{ with nomadVar "nomad/jobs/sabnzbd/env" }}
connections = {{ .EWEKA_CONNECTIONS }}
{{ end }}
ssl = 1
ssl_verify = 3
enable = 1
priority = 0

[categories]
[[*]]
pp = 3
script = None
dir = ""
priority = 0
[[tv]]
pp = 3
script = None
dir = tv
priority = 0
[[movies]]
pp = 3
script = None
dir = movies
priority = 0
EOF
      }
    }
  }
}
