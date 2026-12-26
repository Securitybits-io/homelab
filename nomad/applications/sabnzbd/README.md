# SABnzbd on Nomad

SABnzbd runs as a single LinuxServer container with PUID/PGID 1000. Nomad
loads `templates/sabnzbd.ini.ctmpl` at submission and renders it to
`secrets/sabnzbd.ini` (mode 0600, UID/GID 1000), mounted at `/config/sabnzbd.ini`.
The image uses its standard entrypoint and s6 services.

## Variables

`variables/sabnzbd-env.nv.hcl` defines `IMAGE_TAG`, `SAB_HOSTNAME` and
`EWEKA_CONNECTIONS` at `nomad/jobs/sabnzbd/env` in the default namespace.
Use a hostname for `SAB_HOSTNAME` and 1–50 connections for Eweka (default 8).

Preserve `nomad/jobs/sabnzbd/secrets` and ensure it contains:

- `SAB_USER` and `SAB_PASS`: web login credentials.
- `SAB_API_KEY`: a randomly generated 32-character hexadecimal API key.
- `EWEKA_USER` and `EWEKA_PASS`: Eweka credentials.

Credentials must not contain three consecutive single quotes (`'''`), which
are used to quote values in the INI. The workload identity needs read access to
both variable paths. Keep `NZBPLANET_KEY` for Prowlarr; do not reuse it as the
SAB API key. Configure Prowlarr and Sonarr/Radarr integrations separately.

## Storage

| Container path | Source |
| --- | --- |
| `/config` | CSI-NFS `sabnzbd-config`: `10.0.11.241:/Securitybits.Systems/Sabnzbd`, subdirectory `config` |
| `/downloads` | Docker CIFS volume `sabnzbd-downloads`: `//10.0.11.241/PlexMedia/Downloads` |

`/config` stores queue, history, logs and backups. The rendered INI is stored in
the allocation and hides any NAS copy at the same path. The old `access.json`
is unused. Confirm NAS path casing, NFS export access and write permissions for
UID/GID 1000. NFS squash or ACLs can prevent image initialization.

The SMB mount contains `/downloads/incomplete-newsnet` and
`/downloads/complete`. The `tv` and `movies` categories complete into their
respective subdirectories. Sonarr/Radarr need matching reported paths or a
remote path mapping. Downloads pause during repair and unpack; adjust the 20G
free-space thresholds for your archives.

Keep one allocation and no canaries. Confirm the old process has stopped before
replacement: the NFS mount and single-node-writer claim do not fence disconnected
clients. Test database locking, durability and recovery, and keep NAS backups.
The old `sabnzbd-incomplete` CSI volume is no longer referenced; do not
unregister it while an old allocation uses it.

## Configuration changes

The INI renders once per allocation. To apply variable changes, stop the job,
wait for the allocation to exit, then submit it again. A task restart alone
does not refresh the INI. Backups may contain credentials; protect them.

The template currently sets `config_lock = 0`. SAB may fail to save settings if
it attempts to atomically replace the bind-mounted INI. Test configuration
writes before relying on them.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`. Run from this directory so
Nomad can load the INI template:

```sh
nomad var put @variables/sabnzbd-env.nv.hcl
# Push the complete secrets variable using the existing workflow; do not log it.
nomad volume register volumes/sabnzbd-config.volume.hcl
nomad job validate sabnzbd.nomad.hcl
nomad job plan sabnzbd.nomad.hcl
# Review the plan before submitting:
nomad job run sabnzbd.nomad.hcl
```

Access the UI at https://sabnzbd.securitybits.io through Traefik HTTPS and
`ip-whitelist@file`, then sign in. Verify DNS and middleware. Internal clients
using Consul discovery need both the address and dynamic host port.

The TCP health check only tests the listener. Test API authentication, Eweka TLS,
downloads and imports separately.
