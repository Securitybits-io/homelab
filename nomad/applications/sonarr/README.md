# Sonarr on Nomad

Sonarr runs as a Nomad service on `nomad-02` using the LinuxServer image. The
image's normal entrypoint uses PUID/PGID 1000 and the Europe/Stockholm timezone.
Nomad registers the service with Consul and exposes container port 8989 through a
dynamic host port. The job uses the default group count of one.

## Variables

`variables/env.nv.hcl` defines `nomad/jobs/sonarr/env` in the default namespace.
`IMAGE_TAG` selects the `linuxserver/sonarr` image version (currently `4.0.20`).
The task renders it into `local/.env` as an environment variable. The workload
identity must be able to read this Nomad Variable. Changing the variable triggers
a task restart through the template's default change behavior.

## Storage

| Container path | Source |
| --- | --- |
| /config | CSI-NFS `sonarr-config`: `10.0.11.241:/Securitybits.Systems/Sonarr`, subDir `config` |
| /backups | Docker CIFS volume `sonarr-backup`: `//10.0.11.241/Securitybits.systems/Sonarr` |
| /tv | Docker CIFS volume `plexmedia-series`: `//10.0.11.241/PlexMedia/Series` |
| /downloads/complete | Docker CIFS volume `downloads-complete`: `//10.0.11.241/PlexMedia/downloads/complete` |

`/config` holds Sonarr's persistent configuration and database; the allocation's
sticky, migratable ephemeral disk does not replace it. The `/backups` mount makes
a backup destination available, but Sonarr must be configured to use it. Confirm
NAS share casing, access and write permissions for the container, and ensure the
NFS plugin and export are available before registering the CSI volume. Existing
Docker volumes may retain their original options when reused.

The NFS declaration uses `nolock`, `soft` and `async`; test database durability,
locking and recovery on the live storage, and keep usable backups. Although the
CSI capability permits multiple writers, run only one Sonarr instance against the
same configuration database and confirm the old process has stopped before a
replacement starts. Verify download paths and NAS directory casing match those
reported by download clients; configure a remote path mapping if they do not.

## Lifecycle and configuration changes

Nomad checks `/ping` every 30 seconds with a two-second timeout. The update stanza
uses service checks and enables automatic revert, but `max_parallel = 0` prevents
Nomad from automatically performing rolling updates of existing allocations.
Review the plan and manage replacement deliberately when applying job changes.
The task restart policy retries up to 720 times within 12 hours, with a 60-second
delay and `delay` mode; Nomad allows 20 seconds for shutdown. Node placement is
restricted to `nomad-02`, so the job cannot fail over to another node without a
job change.

Sonarr's application settings and API key are managed by Sonarr in `/config`;
submitting the job does not configure download clients, indexers or imports.
Preserve and test backups before upgrades, especially when changing `IMAGE_TAG`.
The health check confirms the HTTP endpoint responds, not that downloads or
imports work.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`. From this directory:

```sh
nomad var put @variables/env.nv.hcl
nomad volume register volumes/config.volume.hcl
nomad job validate sonarr.nomad.hcl
nomad job plan sonarr.nomad.hcl
# Review the plan before submitting:
nomad job run sonarr.nomad.hcl
```

Browser endpoint: https://sonarr.securitybits.io through the existing Traefik HTTPS
router and `ip-whitelist@file` middleware. Ensure DNS, the certificate resolver and
middleware exist, and configure Sonarr authentication as appropriate. Internal
clients using service discovery need both the Consul address and the dynamic host
port. Test access, download client connectivity and an import after deployment.
