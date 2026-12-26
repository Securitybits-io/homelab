# IT Tools on Nomad

Browser-based utilities for IT work. The job runs on nodes with the `web` role and registers with
Consul. Traefik routes HTTPS traffic to the dynamically assigned host port.

## Variables and storage

`variables/it-tools-env.nv.hcl` defines `IMAGE_TAG` at
`nomad/jobs/it-tools/env` in the default namespace. The task renders it into
`local/.env` and uses it with the `corentinth/it-tools:` image prefix. The workload identity
needs read access to that variable. Changes to the rendered environment trigger
a task restart.

No persistent volume is configured. Data stored inside the container may be lost
when it is replaced; a jobspec rollback does not restore that data.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`, then run from this directory:

```sh
nomad var put @variables/it-tools-env.nv.hcl
nomad job validate it-tools.nomad.hcl
nomad job plan it-tools.nomad.hcl
# Review the plan before submitting:
nomad job run it-tools.nomad.hcl
```

The endpoint is https://it-tools.securitybits.io. The router uses Authelia (`authelia@consulcatalog`).
Ensure DNS, Traefik, its certificate resolver and any middleware are available.
The TCP check runs every 10 seconds and verifies only that the port accepts
connections. Test the application through the browser after deployment.
