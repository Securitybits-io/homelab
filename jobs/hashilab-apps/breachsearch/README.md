# Breachsearch — plain Nomad PoC

Separate Nomad jobspecs, official containers, Nomad templates and CSI volume declarations.
No deployment scripts, added Ansible playbooks, custom images or Actions workflows.
Use your existing Ansible Vault -> Nomad Variables deployment flow.

## Components

| Job | Purpose |
|---|---|
| breachsearch-masters | Three masters on distinct clients; individual QNAP state volumes |
| breachsearch-data | Three data/ingest allocations on nomad-04, 6 GB RAM / 3 GB heap each |
| breachsearch-kibana | Traefik HTTPS at kibana.securitybits.io, ip-whitelist@file |
| breachsearch-bootstrap | Standard curl container applies JSON configuration via Elasticsearch API |
| breachsearch-filebeat | Standard Filebeat container, manually dispatched, native input-file deletion |

All jobs: datacenters `["*"]`, namespace `default`. Elasticsearch, Kibana and Filebeat
are pinned to 9.5.5 in variable declarations. Bootstrap uses the standard curl image.
The bootstrap job applies an index template, shared snapshot repository and daily
snapshot policy. It uses curl's native configuration format, without shell or Python.

Elasticsearch users, roles and native TLS are disabled as requested. API traffic from
Kibana/Filebeat/bootstrap uses Envoy mTLS between allocations; Elasticsearch HTTP
listens on allocation loopback. Node transport is direct TCP, restricted to cluster
hosts by your network controls. Traefik terminates browser TLS; its backend is HTTP.
NFS traffic is not routed through Envoy.

## One-time prerequisites

Existing Nomad Docker driver, bridge CNI, Consul mesh/workload identities, CSI-NFS plugin
ID `nfs`, and Traefik Consul Catalog integration. CSI node plugins must run on eligible
clients. Workload identities need reads on their `nomad/jobs/JOB_NAME/env` paths,
including dispatched Filebeat/bootstrap children. Use existing homelab ACL conventions.

Merge `client/nomad-04.hcl` into nomad-04's existing client configuration. It registers
`/mnt/elasticsearch` as host volume `elasticsearch-data`. Create the parent and its
three subdirectories on that host with numeric UID 1000/GID 0 ownership. Do not
recursively change ownership of unrelated files:

```bash
sudo install -d -o 1000 -g 0 -m 0750 /mnt/elasticsearch
sudo install -d -o 1000 -g 0 -m 0750 /mnt/elasticsearch/data-0
sudo install -d -o 1000 -g 0 -m 0750 /mnt/elasticsearch/data-1
sudo install -d -o 1000 -g 0 -m 0750 /mnt/elasticsearch/data-2
```

Install `client/99-elasticsearch.conf` under `/etc/sysctl.d/` on every eligible
Elasticsearch client and apply it with `sudo sysctl --system`. Restart/reload the
Nomad client after changing client volume configuration. Avoid swap for Elasticsearch.

NFS declarations use server `10.0.11.241` and these paths:

- `/Securitybits.Systems/Elasticsearch/data/master-0` through `master-2`
- `/Securitybits.Systems/Elasticsearch/data/snapshots`
- `/Securitybits.Systems/Elasticsearch/data/filebeat-state`
- `/Securitybits.Archive/Databases/filebeat-import`

Ensure all exist, are mountable over NFS, and permit UID 1000/GID 0 to write; imports
also need delete permission. If only a parent share is exported, adjust `share` and
use the CSI driver's `subDir` convention. SMB permissions alone do not establish NFS
permissions. Use hard mounts and working locks, without soft/nolock. Master volumes
are separate; snapshots use the same shared directory on every master and data node.

## Register configuration

Run Nomad commands from this bundle's root; external HCL `file()` paths are relative
to that working directory. Have your existing Ansible playbook register the files in
`variables/*.env.hcl`. No application credentials are needed in this PoC. The optional
`secrets.example.hcl` is only a format example, not something to register unchanged.

Register volumes individually (or put these same commands in your existing pipeline):

```bash
nomad volume register volumes/breachsearch-master-0.hcl
nomad volume register volumes/breachsearch-master-1.hcl
nomad volume register volumes/breachsearch-master-2.hcl
nomad volume register volumes/breachsearch-backups.hcl
nomad volume register volumes/breachsearch-filebeat-state.hcl
nomad volume register volumes/breachsearch-import.hcl
consul config write consul/breachsearch-api.hcl
```

The Consul intentions file authorizes the three client service identities to reach the
Elasticsearch API. Consul configuration uses its own CLI, not a custom deployment tool.

## First startup — empty master state only

```bash
nomad job run -var='initial_bootstrap=true' jobs/breachsearch-masters.nomad.hcl
```

Wait for three masters in the SAME cluster. Use the Nomad UI and run the following
against a running master allocation; replace MASTER_ALLOC_ID with its actual ID:

```bash
nomad alloc exec -task elasticsearch MASTER_ALLOC_ID curl -fsS 'http://127.0.0.1:9200/_cluster/health?pretty'
```

Once formed, remove the initial bootstrap setting:

```bash
nomad job run jobs/breachsearch-masters.nomad.hcl
```

Wait for the rolling update to complete. NEVER use initial_bootstrap=true for an
existing cluster, ordinary restart, recovery or scale-out.

```bash
nomad job run jobs/breachsearch-data.nomad.hcl
```

Wait for six Elasticsearch nodes, including three data nodes, using the same health
command. Then register and dispatch the configuration job:

```bash
nomad job run jobs/breachsearch-bootstrap.nomad.hcl
nomad job dispatch breachsearch-bootstrap
```

Inspect the dispatched child's status and logs. Wait for the actual batch task to
complete, not just successful allocation placement. The job does not independently
wait for cluster readiness; dispatch it after the six nodes are ready. It retries
connection refusals while the Envoy listener starts.

The job installs three-primary-shard / zero-replica mappings and verifies the snapshot
repository. The snapshot policy runs at 02:30 UTC and retains up to 14 snapshots/14 days.
Its data selection is breachsearch-records-*; it does not include Kibana saved objects.
It does not delete indices. It is safe to rerun after configuration changes.

```bash
nomad job run jobs/breachsearch-kibana.nomad.hcl
nomad job run jobs/breachsearch-filebeat.nomad.hcl
```

Submitting Filebeat's parent does not start ingestion. Once Kibana is ready, create a
data view in Stack Management named `Breachsearch`, pattern `breachsearch-records-*`,
without a time field. It can be created after the first smoke import if Kibana asks
for an existing matching index.

## Import with standard Filebeat

Copy `samples/smoke.ndjson` to:
`\\10.0.11.241\Securitybits.Archive\Databases\filebeat-import`.

```bash
nomad job dispatch -meta import_id=smoke-001 breachsearch-filebeat
```

Use lowercase letters/digits/underscores/hyphens for import_id. The index name is
`breachsearch-records-IMPORT_ID`. Choose collection-level IDs rather than one per tiny
file, to avoid unnecessary shards. Retry the same ID to continue targeting that index.

Filebeat reads top-level `/imports/*.ndjson` files, including new arrivals while it is
running. Its registry persists under `/state/filebeat` on CSI-NFS. Use only one active
import at a time; Filebeat's data-path locking must work across NFS clients.

Native deletion is enabled at EOF after output acknowledgements and a 30-second grace
period. The import directory is mounted read/write. Keep originals elsewhere and only
place disposable normalized copies here. Publish files as `.partial`, then rename to
`.ndjson` after completion; never append/overwrite a published file during ingestion.

Output acknowledgements can include dropped records. Therefore deletion is NOT
independent verification that every record was indexed. Malformed JSON/mapping errors
can produce missing/unusable records even when an input gets removed. No custom
prevalidation or verification is included, as requested. Filebeat uses at-least-once
delivery, so retries may create duplicates.

**Standard filestream does not support --once. Filebeat stays running after the folder
empties.** This bundle contains no completion helper. When files are processed, stop
the dispatched CHILD job (not the parameterized parent):

```bash
nomad job stop 'breachsearch-filebeat/dispatch-ACTUAL_CHILD_ID'
```

Copy the exact child job ID from the dispatch output. Stopping it also stops Envoy.
You can later start a fresh dispatch using the same persistent registry. A manually
stopped import is not a naturally completed successful batch job.

Confirm that both sample records appear in Kibana and the sample file disappears.
Test interruption and resume before loading real collections. Monitor allocation logs
for rejected records. Empty/tiny files can remain depending on fingerprint behavior;
the configured fingerprint length is 64 bytes and the sample exceeds that size.

## Input format

UTF-8 NDJSON, one object per line with a final newline. Strings or null for `DumpName`,
`Username`, `Password`, `Hash`, `Hashformat`, `Domain`; boolean or null for `Cracked`.
Values are preserved. Exact-match keyword mappings are used. Extra fields stay in
_source but are not dynamically indexed. No normalization code or Logstash is included.

## Updates and future GitOps

The repository is declarative: jobspecs, input templates, volume declarations, Nomad
Variables. Your runner can run your existing Ansible registration followed by these
same Nomad commands. No dependency on a local deployment framework or generated state.

Templates use change_mode=noop so registering variables does not simultaneously
restart every Elasticsearch process. After changing image tags or template contents,
submit the relevant jobspec, then explicitly roll-restart that job when needed:

```bash
nomad job restart -yes -on-error=fail -batch-size=1 -batch-wait=30s breachsearch-masters
nomad job restart -yes -on-error=fail -batch-size=1 -batch-wait=30s breachsearch-data
nomad job restart -yes -on-error=fail -batch-size=1 breachsearch-kibana
```

These commands restart in batches; they do not perform Elasticsearch-aware shard
relocation or prove quorum. Inspect cluster health between changes. Stop an active
Filebeat child before changing its configuration. New dispatches pick up current vars.

Zero replicas means data-node restarts temporarily make their shards unavailable.
All data allocations share one physical host and one NVMe. Aim initially for about
300 GB aggregate indices out of 400 GB free, measure a representative 10–20 GB import,
and keep disk watermarks enabled. NAS snapshots are required for recovery if local data
is lost; a QNAP failure affects all three masters and the backups.

Do not use canaries or overlapping processes against the same data path. Allocation
indices select data directories, but Elasticsearch's own data lock remains essential.
When expanding to new hosts, provision local volumes and migrate deliberately; local
directories do not follow allocations. Drain shards before any data-node scale-in.

## Validation and remaining live checks

The jobspecs and JSON/YAML configuration have been checked locally. Driver execution,
QNAP mounts/locking, Consul ACLs/mTLS, Traefik, native Filebeat deletion and snapshot
restoration still need testing in your homelab. See VALIDATION.txt for the exact local
checks. No deployment was performed from this environment.

References:
https://www.elastic.co/docs/reference/beats/filebeat/delete-file-guide
https://www.elastic.co/docs/reference/beats/filebeat/command-line-options
https://developer.hashicorp.com/nomad/docs/job-specification/template
