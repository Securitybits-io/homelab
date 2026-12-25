
# Nomad application directory convention

This document defines the preferred structure for individual Nomad applications in the Homelab repository. Use it as the reference when creating new job directories or reorganizing existing ones.

## Objectives

- Keep the jobspec and its application-specific deployment resources together.
- Make each application reproducible from Git, Bitwarden Secrets Manager and the appropriate storage backups.
- Support both manual deployment from a workstation and automated deployment from the Ansible management VM.
- Retain native Nomad file formats wherever possible.

## Repository placement
The [Homelab repository](https://github.com/Securitybits-io/homelab) already organizes Nomad workloads directly under `nomad/`. The following is the current structure on the `main` branch, with representative existing application directories (the list is not exhaustive):

```text
nomad/
├── applications/
│   ├── bazarr/
│   ├── immich/
│   ├── microbin/
│   ├── radarr/
│   └── sonarr/
├── experimental/
│   ├── elasticsearch/
│   ├── terraform-test/
│   └── vault-unsealer/
├── maintenance/
│   ├── diun/
│   ├── nightly-tasks/
│   └── weekly-maintenance/
├── platform/
│   ├── authelia/
│   ├── grafana/
│   ├── loki/
│   ├── nfs-csi-controller/
│   ├── prometheus/
│   ├── telegraf/
│   └── traefik/
└── templates/
    ├── application/
    └── template.nomad.hcl
nomad
```

Adapt the parent path to the established repository layout; this convention does not require relocating existing job categories. The reusable scaffold live at `nomad/templates/application/`.

## Standard application structure

The following tree represents the complete, supported resource layout for an application. It is not a requirement to create every directory or file.

```text
application/
├── application.nomad.hcl
├── application.vars.hcl
├── variables/
│   ├── application.secrets.nv.json
│   ├── application.config.nv.json
│   └── application.users.nv.json
├── config/
│   └── configuration.yml
├── templates/
│   ├── configuration.yml.ctmpl
│   └── environment.env.ctmpl
├── volumes/
│   ├── application-data.volume.hcl
│   └── application-config.volume.hcl
├── policies/
│   └── application.policy.hcl
├── scripts/
│   ├── init.sh
│   └── backup.sh
└── README.md
```

Replace `application` with the actual Nomad job ID or application name as appropriate. Omit unused resources rather than introducing unnecessary files or nesting.

## Naming conventions

| Pattern | Purpose |
| --- | --- |
| `<job-id>.nomad.hcl` | Native Nomad jobspec |
| `<job-id>.vars.hcl` | HCL job input variable values |
| `<application>.<purpose>.nv.json` | Native Nomad runtime variable specification |
| `<purpose>.<extension>` in `config/` | Static configuration |
| `<destination-filename>.ctmpl` | Consul Template source |
| `<application>-<purpose>.volume.hcl` | Native Nomad volume specification |
| `<application>.policy.hcl` | Application-specific ACL policy, when required |
| `README.md` | Deployment, operational and recovery notes |

Use lowercase names and hyphens for multiword identifiers. Use dots to distinguish the resource type. Keep jobspec filenames consistent with their declared Nomad job IDs, and do not rename a deployed job ID casually. When an application requires independently managed Nomad jobs, keep their jobspecs together only if they belong to the same application lifecycle.

## Resource responsibilities

### Jobspec and HCL inputs

The jobspec is the primary resource and lives at the application directory root. Use native Nomad HCL.

HCL input variables are deployment-time parameters, such as an image version, replica count, CPU or memory settings. Declare the input variables in the jobspec and supply their values in an optional `*.vars.hcl` file:

```hcl
image_version = "1.2.3"
cpu           = 500
memory        = 512
replicas      = 1
```

Use a variable file only where it provides meaningful separation. Do not put credentials in HCL input files or pass them in command arguments. Nomad HCL input variables are distinct from the Nomad Variables runtime store.

### Runtime variables: `variables/`

Use native Nomad variable specifications in JSON format. Sensitive variable files must be whole-file encrypted with Ansible Vault; do not convert the native format into an Ansible-specific YAML structure.

For example, the following illustrates the **decrypted** structure with dummy values, not an actual file to commit:

```json
{
  "Namespace": "default",
  "Path": "nomad/jobs/application",
  "Items": {
    "example_secret": "REPLACE_WITH_SECRET"
  }
}
```

Rules:

- One file represents one unique Nomad namespace and variable path.
- Split variables by purpose or lifecycle (e.g. application credentials, user database, runtime configuration).
- Do not use multiple complete variable specifications for the same namespace and path: applying one can replace the items from the other.
- Keep all deployable `*.nv.json` files Vault-encrypted by convention, including non-sensitive runtime configuration if stored in that format. This simplifies automated discovery and plaintext checks.
- Use `ansible-vault edit` to modify existing encrypted files. Do not leave decrypted copies in the repository.
- The Ansible Vault password is fetched on demand from Bitwarden Secrets Manager using the existing shared retrieval mechanism. The `homelab-login` workflow provides authentication; the password and access token must not be stored in Git.
- Use Nomad variable paths appropriate to the workload's job/group/task identity. Custom paths may require explicit ACL permissions; do not assume arbitrary subpaths receive automatic access.
- Preserve existing paths, namespaces and access policies when reorganizing files unless a separate migration has been planned.

### Static configuration: `config/`

Store non-sensitive configuration as the native format expected by the application, such as YAML, TOML, JSON or INI.

This directory is for configuration that does not require runtime substitution. Do not commit credentials, private keys, sensitive user information or generated secret-bearing configurations.

### Dynamic templates: `templates/`

Store Consul Template source files that render configuration or environment files at allocation runtime. Use the `.ctmpl` suffix to distinguish templates from static config.

Examples use the name of the resulting file, such as `configuration.yml.ctmpl` or `environment.env.ctmpl`.

The jobspec must explicitly load or deliver files. For text assets, a Nomad HCL `file()` call in a template block can include local file content at submission time:

```hcl
template {
  data        = file("templates/environment.env.ctmpl")
  destination = "secrets/environment.env"
  env         = true
}
```

When using relative paths like this, run Nomad CLI commands from the application directory (or explicitly resolve paths in the deployment tooling). Local files are read by the CLI; they do not automatically appear on the allocation's filesystem merely because they are present in Git. Configure template destinations, permissions, reload behavior and ownership to match the application.

### Volume definitions: `volumes/`

Keep application-specific CSI or dynamic host volume definitions with the application. This is especially useful for the Homelab's CSI NFS volumes.

- Use native Nomad volume specifications.
- Use descriptive volume IDs and filenames, e.g. `application-data.volume.hcl`.
- Document the intended storage backend and whether a volume is newly created or registered against existing storage.
- The jobspec's volume reference must match the intended registered volume ID.
- Do not store actual persistent volume contents, application databases, backup archives or plaintext storage credentials here.
- Shared storage infrastructure, CSI plugin jobs and static host-volume configuration belong to their existing platform/Ansible lifecycle.
- Never delete, recreate or overwrite existing volumes as part of a routine deployment or directory refactor.

### Application policies: `policies/`

Include custom Nomad ACL policy definitions only when the application requires them. Use existing centrally managed policy directories for cluster-wide or shared policies. Do not duplicate policy definitions; follow the repository's existing policy deployment workflow.

### Utility scripts: `scripts/`

Keep application-specific initialization, migration, health-check, backup and maintenance scripts here when they are genuinely part of the application lifecycle.

Scripts must be executable where required, use LF line endings and avoid hardcoded credentials. Prefer existing shared scripts and Ansible roles for reusable infrastructure-level functionality.

### Application documentation: `README.md`

Document non-obvious operational details:

- Application purpose, required Nomad namespace and dependencies.
- Required runtime variable paths and expected key names, without secret values.
- Configuration and template delivery.
- Volume IDs, registration/creation requirements and backup/restore procedures.
- Deployment sequence and meaningful health checks.
- Rollback limitations, especially database migrations and persistent data.

For simple stateless jobs, keep the documentation short.

## Example: Authelia

```text
authelia/
├── authelia.nomad.hcl
├── variables/
│   ├── authelia.secrets.nv.json
│   └── authelia.users.nv.json
├── templates/
│   ├── configuration.yml.ctmpl
│   └── users_database.yml.ctmpl
├── volumes/
│   └── authelia-data.volume.hcl
└── README.md
```

The two runtime variable files are intentionally separate so that application credentials and the user database can be managed independently. Each must target a distinct Nomad variable path that the workload is authorized to read. The exact paths and volume requirements must be taken from the existing job; the illustrated tree does not imply that Authelia requires this specific volume layout.

## Reusable template directory

For the scaffold itself, use non-deployable example filenames to avoid accidental discovery:

```text
nomad/templates/application/
├── README.md
├── application.nomad.hcl.example
├── application.vars.hcl.example
├── variables/
│   └── application.secrets.nv.json.example
├── config/
│   └── configuration.yml.example
├── templates/
│   └── configuration.yml.ctmpl.example
├── volumes/
│   └── application-data.volume.hcl.example
├── policies/
│   └── application.policy.hcl.example
└── scripts/
    └── init.sh.example
```

The example files must contain only dummy values and placeholders. Deployment tooling should scan the active jobs tree, not the scaffold directory, and match the actual resource suffixes exactly. On copying a scaffold into a new application directory, rename the required files, populate them and encrypt any runtime variable files before committing. Delete unused example files and directories.

## Deployment and validation expectations

1. Authenticate using the existing Homelab login workflow and verify the selected Nomad endpoint, namespace, TLS configuration and ACL permissions.
2. Ensure required policies, dependencies and storage exist. Create/register missing volumes only when explicitly intended.
3. Discover the application's encrypted runtime variable files under `variables/`, validate encryption and target paths, then apply them using the existing Ansible/Nomad deployment mechanism.
4. Plan the job from its application directory. Supply the optional input variable file when present:

   ```bash
   nomad job plan -var-file=application.vars.hcl application.nomad.hcl
   ```

5. Review the plan before running the job; verify allocation status, health checks, mounted volumes and application functionality afterward.
6. Roll back job configurations and variable values deliberately. Database or volume data recovery is a separate operation; a jobspec rollback alone does not restore persistent data.

Avoid a blanket forced overwrite of runtime variables unless the operator has explicitly chosen Git as authoritative for that operation. Variable updates and job deployments are separate operations and may affect running workloads independently.

## Instructions for Codex or other repository agents

When applying this convention:

- Inspect the actual repository and jobspecs before making changes.
- Preserve existing job IDs, variable namespace/path pairs, volume IDs, ACL permissions, and runtime behavior.
- Keep application-specific resources together; keep shared infrastructure configuration under its existing owner.
- Retain native file formats and existing Ansible Vault ciphertext whenever possible.
- Never invent, expose, print, decrypt to tracked files, or commit real secrets.
- Do not change the existing Bitwarden authentication and Vault retrieval workflow.
- Exclude scaffold examples from deployment discovery and plaintext-secret validation intended for real variable files.
- Update paths in jobspecs, scripts, documentation and Ansible discovery tasks when moving files.
- Avoid unrelated refactors, empty directories, duplicated files and new dependencies.
- Validate jobspec references and review the diff. Where a live cluster or credentials are required, report the remaining validation steps rather than claiming success.
- A directory reorganization is not authorization to deploy jobs, replace variables, create/delete volumes, modify ACLs or change running infrastructure.

## References

- [Nomad HCL input variables](https://developer.hashicorp.com/nomad/docs/reference/hcl2/variables)
- [Nomad variable specification](https://developer.hashicorp.com/nomad/docs/other-specifications/variables)
- [Nomad variable access and workload identity](https://developer.hashicorp.com/nomad/docs/concepts/variables)
- [Nomad HCL file function](https://developer.hashicorp.com/nomad/docs/reference/hcl2/functions/file/file)
- [Nomad volume specification](https://developer.hashicorp.com/nomad/docs/other-specifications/volume)
- [Ansible Vault documentation](https://docs.ansible.com/projects/ansible/latest/vault_guide/index.html)

