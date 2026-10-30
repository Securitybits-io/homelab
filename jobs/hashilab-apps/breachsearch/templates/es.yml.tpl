cluster.name: breachsearch
node.name: {{ env "ES_ROLE" }}-{{ env "NOMAD_ALLOC_INDEX" }}
node.roles: [{{ env "ES_ROLES" }}]
path.data: {{ env "ES_DATA" }}
path.repo: ["/mnt/elasticsearch-backups"]
xpack.security.enabled: false
xpack.security.autoconfiguration.enabled: false
xpack.security.transport.ssl.enabled: false
xpack.security.http.ssl.enabled: false
http.host: 127.0.0.1
http.port: 9200
transport.bind_host: 0.0.0.0
transport.port: 9300
transport.publish_host: {{ env "NOMAD_IP_transport" }}
transport.publish_port: {{ env "NOMAD_HOST_PORT_transport" }}
discovery.seed_hosts: [{{ range $i, $s := service "breachsearch-master-transport|any" }}{{ if $i }}, {{ end }}"{{ $s.Address }}:{{ $s.Port }}"{{ end }}]
{{ if eq (env "INITIAL_BOOTSTRAP") "true" }}
cluster.initial_master_nodes: ["master-0", "master-1", "master-2"]
{{ end }}
