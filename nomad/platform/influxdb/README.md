# InfluxDB for Telegraf on Nomad

This job runs InfluxDB 1.8 for Telegraf metrics. One allocation runs on a node
with the `management` role and registers `influxdb-telegraf` with Consul on
static port 8086. Grafana, Chronograf and Telegraf use that service.

## Variables and storage

The task renders `nomad/jobs/influxdb-telegraf/secrets` into
`secrets/file.env` as environment variables. The variable must contain `bucket`,
`admin_user`, `admin_password`, `telegraf_user` and `telegraf_password`. Use the
existing secrets workflow to manage it; the job identity needs read access.
Changes to the rendered environment trigger a task restart.

The host directory `/docker/data/InfluxDB/Telegraf` is mounted at
`/var/lib/influxdb`. Ensure it exists and is writable on the selected management
node. It is local to that node: a replacement on another node will not have the
same data unless storage is provided there. Keep and test backups; rolling back
the jobspec does not restore the database.

## Deployment

Set `NOMAD_ADDR` and any required `NOMAD_TOKEN`. Ensure the secrets variable and
host storage are ready, then run from this directory:

```sh
nomad job validate influxdb-telegraf.nomad.hcl
nomad job plan influxdb-telegraf.nomad.hcl
# Review the plan before submitting:
nomad job run influxdb-telegraf.nomad.hcl
```

The Consul HTTP check calls `/ping` every 10 seconds. It checks availability, not
metric writes or queries. Verify Telegraf writes and Grafana queries separately.
