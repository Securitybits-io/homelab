processors:
  - fingerprint:
      fields:
        - DumpName
        - Username
        - Password
        - Hash
        - Hashformat
        - Cracked
        - Domain
      target_field: "@metadata._id"
      method: sha256
      ignore_missing: true
  - script:
      lang: javascript
      source: >
        function process(event) {
          var name = event.Get("DumpName");
          var index = typeof name === "string"
            ? name.toLowerCase().replace(/[^a-z0-9_-]+/g, "-")
            : "unknown";
          event.Put("@metadata.dump_index", index || "unknown");
        }

filebeat.inputs:
  - type: filestream
    id: breachsearch-import
    paths: ["/imports/*.ndjson"]
    prospector.scanner.check_interval: 5s
    prospector.scanner.fingerprint.length: 64
    file_identity.fingerprint: ~
    close.reader.on_eof: true
    parsers:
      - ndjson:
          target: ""
          add_error_key: true
    delete:
      enabled: true
      grace_period: 30s
path.data: /state/filebeat
filebeat.shutdown_timeout: 60s
setup.ilm.enabled: false
setup.template.enabled: false
output.elasticsearch:
  hosts: ["http://127.0.0.1:19200"]
  index: "breachsearch-records-%{[@metadata.dump_index]}"
  bulk_max_size: 500
  worker: 1
logging.to_files: false
