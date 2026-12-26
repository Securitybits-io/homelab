# MicroBin on Nomad

Paste and file sharing. The job runs on nodes with the `web` role and registers with
Consul. Traefik routes HTTPS traffic to the dynamically assigned host port.

## Variables and storage

`variables/microbin-env.nv.hcl` defines `IMAGE_TAG` at
`nomad/jobs/microbin/env` in the default namespace. The task renders it into
`local/.env` and uses it with the `danielszabo99/microbin:` image prefix. The workload identity
needs read access to that variable. Changes to the rendered environment trigger
a task restart.

No persistent volume is configured. Pastes and uploaded files may be lost when
the container is replaced; arrange persistent storage and backups before relying
on them. A jobspec rollback does not restore data.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`, then run from this directory:

```sh
nomad var put @variables/microbin-env.nv.hcl
nomad job validate microbin.nomad.hcl
nomad job plan microbin.nomad.hcl
# Review the plan before submitting:
nomad job run microbin.nomad.hcl
```

The endpoint is https://microbin.securitybits.io. The router uses Authelia (`authelia@consulcatalog`).
Ensure DNS, Traefik, its certificate resolver and any middleware are available.
The TCP check runs every 10 seconds and verifies only that the port accepts
connections. Test the application through the browser after deployment.
