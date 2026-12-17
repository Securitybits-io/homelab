variable "master_count" {
  type        = number
  description = "Number of Elasticsearch master nodes. Must be at least 3."
  default     = 3

  validation {
    condition     = var.master_count >= 3
    error_message = "Elasticsearch master_count must be at least 3."
  }
}

job "elasticsearch-master" {
  datacenters = ["dc"]
  type        = "service"

  # constraint {
  #   attribute = "${meta.node_roles}"
  #   operator  = "=="
  #   value     = "dev"
  # }

  group "master" {
    count = var.master_count

    update {
      max_parallel      = 1
      min_healthy_time  = "30s"
      healthy_deadline  = "5m"
      progress_deadline = "10m"
      auto_revert       = true
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "30s"
      mode     = "delay"
    }

    network {
      mode = "bridge"

      port "api" {
        to = 9200
      }

      port "transport" {
        to = 9300
      }
    }

    volume "es_master_data" {
      type      = "host"
      read_only = false
      source    = "es_base"
    }

    service {
      name = "es-master-api"
      port = "api"
      tags = [
        "elasticsearch",
        "elasticsearch-master",
        "connect",
      ]

      connect {
        sidecar_service {}
      }
    }

    service {
      name = "es-master-api-check"
      port = "api"
      tags = [
        "elasticsearch",
        "elasticsearch-master",
        "api",
      ]

      check {
        name     = "http-api-listening"
        type     = "tcp"
        port     = "api"
        interval = "10s"
        timeout  = "2s"
      }
    }

    service {
      name = "es-master-transport"
      port = "transport"
      tags = [
        "elasticsearch",
        "elasticsearch-master",
        "transport",
      ]

      check {
        name     = "transport-listening"
        type     = "tcp"
        port     = "transport"
        interval = "10s"
        timeout  = "2s"
      }
    }

    task "certificates" {
      driver = "docker"
      lifecycle {
        hook    = "prestart"
        sidecar = false
      }

      config {
        image = "elastic/elasticsearch:8.1.0"
        args = [
          "bash",
          "-ec",
          <<-EOT
            mkdir -p /alloc/certs
            if [ ! -f /alloc/certs/transport.key ] || [ ! -f /alloc/certs/transport.crt ]; then
              openssl req -x509 -newkey rsa:4096 -sha256 -days "${CERT_DAYS}" -nodes \
                -keyout /alloc/certs/transport.key \
                -out /alloc/certs/transport.crt \
                -subj "/CN=${ES_NODE_NAME}" \
                -addext "subjectAltName=DNS:${ES_NODE_NAME},DNS:localhost,IP:127.0.0.1"
            fi
            chmod 0640 /alloc/certs/transport.key
            chmod 0644 /alloc/certs/transport.crt
          EOT
        ]
      }

      template {
        data = <<-EOH
          ES_NODE_NAME="master-${NOMAD_ALLOC_INDEX}"
          {{ with nomadVar "nomad/jobs/elasticsearch-master/env" }}
          CERT_DAYS="{{ .CERT_DAYS }}"
          {{ else }}
          CERT_DAYS="3650"
          {{ end }}
        EOH

        destination = "local/certificates.env"
        change_mode = "restart"
        env         = true
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }

    task "master" {
      driver = "docker"

      volume_mount {
        volume      = "es_master_data"
        destination = "/mnt/es-master"
      }

      template {
        data = <<-EOF
          cluster.name: breachsearch-cluster
          node.name: master-{{ env "NOMAD_ALLOC_INDEX" }}
          node.roles: ["master"]
          path.data: /mnt/es-master/master-{{ env "NOMAD_ALLOC_INDEX" }}/data
          path.logs: /mnt/es-master/master-{{ env "NOMAD_ALLOC_INDEX" }}/logs
          network.host: 0.0.0.0
          http.port: 9200
          transport.port: 9300
          discovery.seed_hosts: [{{ range $idx, $s := service "es-master-transport" }}{{ if $idx }}, {{ end }}"{{ $s.Address }}:{{ $s.Port }}"{{ end }}]
          cluster.initial_master_nodes: ["master-0", "master-1", "master-2"]
          xpack.security.enabled: true
          xpack.security.http.ssl.enabled: false
          xpack.security.transport.ssl.enabled: true
          xpack.security.transport.ssl.verification_mode: none
          xpack.security.transport.ssl.key: /usr/share/elasticsearch/config/certs/transport.key
          xpack.security.transport.ssl.certificate: /usr/share/elasticsearch/config/certs/transport.crt
        EOF

        destination = "local/elastic/elasticsearch.yml"
        change_mode = "restart"
      }

      template {
        data = <<-EOH
          {{ with nomadVar "nomad/jobs/elasticsearch-master/env" }}
          ES_JAVA_OPTS="{{ .ES_JAVA_OPTS }}"
          ELASTIC_PASSWORD="{{ .ELASTIC_PASSWORD }}"
          {{ else }}
          ES_JAVA_OPTS="-Xms512m -Xmx512m"
          ELASTIC_PASSWORD="changeme"
          {{ end }}
        EOH

        destination = "local/elasticsearch.env"
        change_mode = "restart"
        env         = true
      }

      config {
        image = "elastic/elasticsearch:8.1.0"
        ports = [
          "api",
          "transport",
        ]
        volumes = [
          "local/elastic/elasticsearch.yml:/usr/share/elasticsearch/config/elasticsearch.yml",
          "${NOMAD_ALLOC_DIR}/certs:/usr/share/elasticsearch/config/certs",
        ]
      }

      resources {
        cpu    = 1024
        memory = 2048
      }
    }
  }
}
