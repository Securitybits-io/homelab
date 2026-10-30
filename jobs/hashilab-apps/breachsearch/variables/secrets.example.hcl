# Optional pattern for future secrets; no Elasticsearch or SMB credentials are required.
# Encrypt populated copies with Ansible Vault before committing them.
path      = "nomad/jobs/breachsearch-kibana/secrets"
namespace = "default"
items {
  EXAMPLE = "replace-before-registering"
}
