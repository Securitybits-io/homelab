# OmniTools on Nomad

Browser-based utility tools. The job runs on nodes with the `web` role and registers with
Consul. Traefik routes HTTPS traffic to the dynamically assigned host port.

## Variables and storage

`variables/omnitools-env.nv.hcl` defines `IMAGE_TAG` at
`nomad/jobs/omnitools/env` in the default namespace. The task renders it into
`local/.env` and uses it with the `iib0011/omni-tools:` image prefix. The workload identity
needs read access to that variable. Changes to the rendered environment trigger
a task restart.

The image tag is `latest`, so the image can change without a variable update.

No persistent volume is configured. Data stored inside the container may be lost
when it is replaced; a jobspec rollback does not restore that data.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`, then run from this directory:

```sh
nomad var put @variables/omnitools-env.nv.hcl
nomad job validate omnitools.nomad.hcl
nomad job plan omnitools.nomad.hcl
# Review the plan before submitting:
nomad job run omnitools.nomad.hcl
```

The endpoint is https://omnitools.securitybits.io. The router uses no middleware specified in the jobspec.
Ensure DNS, Traefik, its certificate resolver and any middleware are available.
The TCP check runs every 10 seconds and verifies only that the port accepts
connections. Test the application through the browser after deployment.

The existing Nomad group is named `cyberchef`; it is preserved for compatibility.
