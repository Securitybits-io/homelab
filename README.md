# Securitybits Homelab

[![GitHub repo size](https://img.shields.io/github/repo-size/Securitybits-io/homelab?label=repo%20size)](https://github.com/Securitybits-io/homelab)
[![GitHub last commit](https://img.shields.io/github/last-commit/Securitybits-io/homelab?label=last%20commit)](https://github.com/Securitybits-io/homelab/commits/main)
[![GitHub License](https://img.shields.io/github/license/Securitybits-io/homelab)](LICENSE)
![Terraform files](https://img.shields.io/badge/Terraform_files-14-7B42BC?logo=terraform&logoColor=white)
![Nomad jobs](https://img.shields.io/badge/Nomad_jobs-47-00CA8E?logo=nomad&logoColor=white)
![Ansible roles](https://img.shields.io/badge/Ansible_roles-15-EE0000?logo=ansible&logoColor=white)

Infrastructure as code and operational runbooks for the Securitybits homelab. The repository provisions Proxmox VMs with Terraform, configures hosts with Ansible, and runs services through HashiCorp Nomad.

## Current Status

Last documentation refresh: 2026-12-17.

| Area | Status |
| --- | --- |
| Proxmox templates | `terraform/templates/` manages a Debian 13 Trixie cloud image, cloud-init snippet, and template VM through the BPG Proxmox provider. |
| Workload VMs | `terraform/infrastructure/` manages infrastructure in Terraform Cloud. Hashistack VMs are on the Debian 13/BPG pattern; `ansible`, `plex`, and private VMs still use the older Telmate Ubuntu clone pattern. |
| Configuration | `ansible/` applies common hardening, SSH, Docker, Consul, Nomad, Vault, Alloy, SMB mounts, Plex, and supporting roles. |
| Scheduling | `nomad/` contains Nomad job specs split into apps, services, support, and development workloads. |
| Secrets | Nomad variable files are deployed from Ansible host vars. Treat all `*.nv.hcl` and vault files as sensitive unless proven otherwise. |
| Documentation | Operational procedures live in `docs/`, including Terraform lifecycle, provisioning, Nomad operations, secrets handling, architecture, and Plex migration. |

## Repository Stats

| Metric | Count |
| --- | ---: |
| Files (non-ignored, from `rg --files`) | 356 |
| Terraform files | 14 |
| Nomad job spec files (`.nomad` / `.nomad.hcl`, including development) | 47 |
| Ansible roles | 15 |
| Ansible YAML files | 91 |
| Nomad variable files (`*.nv.hcl`) | 44 |
| Documentation files under `docs/` | 8 |

## Homelab Diagrams

Configuration snapshot from the pfSense backup and repository definitions. Dashed connections and equipment details marked unconfirmed require verification.

![Homelab network overview](docs/diagram/out/homelab.png)

[Compute and Nomad](docs/diagram/out/services.png) | [Branded applications](docs/diagram/out/services-apps.png) | [Hosts and VMs](docs/diagram/out/hosts-2.png) · [Sources and rebuild instructions](docs/diagram/README.md)

## Architecture

```mermaid
flowchart TD
  repo["Homelab repository"]
  tf_templates["terraform/templates/ Terraform Cloud workspace: templates"]
  tf_infra["terraform/infrastructure/ Terraform Cloud workspace: infrastructure"]
  proxmox["Proxmox cluster"]
  debian_template["Debian 13 Trixie VM template"]
  legacy_vms["Legacy Ubuntu clone VMs"]
  hashistack_vms["Debian Hashistack VMs"]
  ansible["Ansible control playbooks"]
  nomad["Nomad cluster"]
  jobs["nomad/ Nomad specs"]
  vars["Nomad vars from ansible/host_vars/nomad/jobs-vars"]
  services["Apps, services, support jobs"]
  dns["Namecheap DNS"]

  repo --> tf_templates
  repo --> tf_infra
  repo --> ansible
  repo --> jobs
  tf_templates --> debian_template --> proxmox
  tf_infra --> hashistack_vms --> proxmox
  tf_infra --> legacy_vms --> proxmox
  tf_infra --> dns
  ansible --> hashistack_vms
  ansible --> legacy_vms
  ansible --> vars --> nomad
  jobs --> nomad --> services
```

## Layout

| Path | Purpose |
| --- | --- |
| `terraform/templates/` | Terraform root for base VM templates and cloud-init snippets. |
| `terraform/infrastructure/` | Terraform root for workload VMs and DNS records. |
| `ansible/` | Inventory, playbooks, host vars, roles, and Nomad variable deployment. |
| `nomad/` | Nomad job specifications and job-local env/volume files. |
| `apps/` | Remaining standalone application configuration (currently `stash/`). |
| `docs/` | Architecture notes and operational procedures. |

Terraform commands run inside either child root, not the `terraform/` parent. Nomad workload folders retain their `hashilab-*` names under `nomad/`.

## Documentation

- [Architecture](docs/architecture.md)
- [Terraform Lifecycle](docs/terraform.md)
- [Ansible Provisioning](docs/ansible.md)
- [Nomad Operations](docs/nomad.md)
- [Secrets Handling](docs/secrets.md)
- [Operational Procedures](docs/operations.md)
- [Plex Media Server Migration](docs/plexmediaserver-migration.md)

## Common Workflows

### Create or Update the Debian 13 Template

Use the template root when changing the base image, template VM, or generic cloud-init snippet.

```bash
cd terraform/templates
terraform init
terraform plan
terraform apply
```

The template VM intentionally stays generic. Hostnames, service roles, storage mounts, and application packages belong in workload Terraform or Ansible.

### Manage Workload Infrastructure

Use the workload root for Nomad, Consul, Vault, legacy VMs, and DNS.

```bash
cd terraform/infrastructure
terraform init
terraform plan
terraform apply
```

The workload root currently contains both new BPG Proxmox resources and older Telmate resources. Migrate legacy VMs additively and retire old VMs only after the replacement has been provisioned and verified.

### Bootstrap a Host for Ansible

```bash
cd ansible
ansible-playbook -i production --limit <host> playbooks/provision-ssh-key.yml --ask-vault-pass --user=provision --ask-pass
ansible-playbook -i production --limit <host> site.yml --ask-vault-pass --user=provision --ask-pass
```

### Configure the Nomad Cluster

```bash
cd ansible
ansible-playbook -i production nomad.yml --ask-vault-pass
```

The `nomad.yml` playbook configures servers and clients and pushes Nomad variable files with `nomad var put -force`. Its job-copy task still references the removed `../jobs` source; see [Nomad deployment caveat](docs/nomad.md#deploy-jobs-and-variables) before using it.

## Safety Notes

- Run `terraform plan` before any apply.
- Keep `terraform/templates/` and `terraform/infrastructure/` state separate.
- Do not move Terraform state between Telmate and BPG resource types without a deliberate migration plan.
- Treat Namecheap `mode = "OVERWRITE"` as destructive to unmanaged DNS records.
- Do not commit plaintext secrets. Rotate any credential that was committed before the repository is made public.
- Keep stateful app data, such as Plex, separate from VM OS rebuilds.

## Roadmap

### Nomad Apps to Create or Finish

- [x] Authelia
- [ ] Kometa
- [ ] PiHole
- [ ] Umami
- [ ] Papertrail-ng
- [x] Reverse proxy with Traefik
- [x] Ombi
- [ ] Guacamole
- [ ] Kavita Reader
- [ ] Plausible
- [ ] EmulatorJS
- [ ] SocioBoard
- [x] Wazuh
- [x] Immich photo backup
- [ ] Shlink
- [ ] Taskwarrior
- [ ] ActivityWatch
- [ ] Uptime Kuma
- [x] Microbin
