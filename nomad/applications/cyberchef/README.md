# CyberChef on Nomad

Browser-based data transformation tools. The job runs on nodes with the `web` role and registers with
Consul. Traefik routes HTTPS traffic to the dynamically assigned host port.

## Variables and storage

`variables/cyberchef.env.nv.hcl` defines `IMAGE_TAG` at
`nomad/jobs/cyberchef/env` in the default namespace. The task renders it into
`local/.env` and uses it with the `mpepping/cyberchef:v` image prefix. The workload identity
needs read access to that variable. Changes to the rendered environment trigger
a task restart.

No persistent volume is configured. Data stored inside the container may be lost
when it is replaced; a jobspec rollback does not restore that data.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`, then run from this directory:

```sh
nomad var put @variables/cyberchef.env.nv.hcl
nomad job validate cyberchef.nomad.hcl
nomad job plan cyberchef.nomad.hcl
# Review the plan before submitting:
nomad job run cyberchef.nomad.hcl
```

The endpoint is https://cyberchef.securitybits.io. The router uses Authelia (`authelia@consulcatalog`).
Ensure DNS, Traefik, its certificate resolver and any middleware are available.
The TCP check runs every 10 seconds and verifies only that the port accepts
connections. Test the application through the browser after deployment.
