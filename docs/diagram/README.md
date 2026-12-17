# Securitybits branded Homelab diagrams

The default renderer creates a compact dark topology with device cards, smaller
brand icons, a router/switch backbone, nested compute panels and VLAN accents.
SVG and PNG share the same drawing primitives for consistent layouts. The inventory,
pfSense importer and icon cache are retained.

Brand assets come from [Homarr dashboard-icons](https://github.com/homarr-labs/dashboard-icons).
Logos belong to their respective projects. The visual approach was inspired by
[Goblinmine/homelab-diagram](https://github.com/Goblinmine/homelab-diagram/).

![Network and services](out/homelab.png)

## Views

| View | Preview | Scalable image |
| --- | --- | --- |
| Network overview | [PNG](out/homelab.png) | [SVG](out/homelab.svg) |
| Hosts: untagged, VLAN 11, VLAN 22 | [PNG](out/hosts.png) | [SVG](out/hosts.svg) |
| Hosts: VLAN 23, VLAN 25, VLAN 40 | [PNG](out/hosts-2.png) | [SVG](out/hosts-2.svg) |
| Hosts: VLAN 50, VLAN 160 | [PNG](out/hosts-3.png) | [SVG](out/hosts-3.svg) |
| VMs on PVE-node-01 | [PNG](out/services.png) | [SVG](out/services.svg) |
| Applications | [PNG](out/services-apps.png) | [SVG](out/services-apps.svg) |
| Platform services | [PNG](out/services-services.png) | [SVG](out/services-services.svg) |
| Development | [PNG](out/services-dev.png) | [SVG](out/services-dev.svg) |
| Support | [PNG](out/services-support.png) | [SVG](out/services-support.svg) |

![Application brands](out/services-apps.png)

## Folder structure caveat

Job definitions now live in `nomad/hashilab-*`. The renderer in `build.py` still scans the old repository-level `jobs/` directory, and the SABnzbd source metadata in `inventory.yaml` still uses that prefix. Update those references before rebuilding; otherwise the renderer will omit the moved workloads. Existing images are retained snapshots.

## Build

The default renderer needs Python 3, PyYAML, Pillow and DejaVu Sans regular/bold
fonts at `/usr/share/fonts/truetype/dejavu` (Linux/WSL). It does not require Graphviz
or Python Diagrams. Dependencies already available in this session were used.

From the repository root:

```bash
python3 docs/diagram/fetch_icons.py   # only when adding or refreshing icons
python3 docs/diagram/build.py
```

`fetch_icons.py` caches mappings from `inventory.yaml`. Builds work offline once
icons are cached. Unknown brands use a neutral symbol. SVGs embed their logos and
have no external image references. `jobs.json` records extracted job declarations;
this extraction is not a complete HCL parser.

```bash
python3 docs/diagram/build.py --output /tmp/homelab-previews
```

The renderer regenerates the nine PNG/SVG views listed above. Python dependencies
are listed in `requirements.txt`; install them in an isolated environment if needed.

## Update inventory

- `icons`: local icon key to Homarr PNG filename (without extension).
- `host_icons`: hostname to icon key; unknown host OS/hardware uses a generic icon.
- Network host entries may override `icon` directly.
- `job_icons`: job ID to icon key; matching job IDs use their own icon by default.
- `compute`: curated hypervisor, Nomad and control-service membership.
- `equipment`: curated external devices and brand keys.

The pfSense importer preserves the icon mappings and equipment. Imported hosts use
`host_icons` on subsequent renders. Keep raw backups outside Git:

```bash
python3 docs/diagram/import_pfsense.py /path/to/config.xml --date YYYY-MM-DD
python3 docs/diagram/build.py
```

## Sources and uncertainty

The 2026-11-13 pfSense backup supplies VLAN tags, private interface subnets/gateways
and DHCP reservations. Owner statements supply external equipment context.
Repository job declarations supply service names; they include development examples
and do not establish running state. Owner corrections take precedence over the backup:
PVE-node-02, Nomad-dev and VLAN 51 are retired; Nomad-04 is physical on Core;
the listed VMs run on PVE-node-01. Unifi-Spine connects WorkTop, LapTop, Desktop,
and RIGOL DS1054Z. Desktop retains both reserved addresses from the backup.

`storage` lists the QNAP TS-832x shares. `workload_categories` provides example
Media, Photos, Logging, Monitoring, Search, Tools, Ingress/access, and maintenance
groups within the existing workload folders. These categories do not modify jobs,
namespaces, constraints or allocations. `job_include` limits the Dev view to
Vault-unsealer, while keeping all source jobs untouched.

`import_overrides` excludes retired VLANs/hosts and preserves owner-corrected names
on subsequent imports. VLANs are sorted untagged first, then numerically.
`display` changes visible labels without changing source job IDs or host references.

All depicted physical connections are confirmed by the owner and drawn solid
turquoise. VLAN colours distinguish networks. Switch port numbers, link speeds
and QNAP dual-interface identity remain unspecified.

Raw XML, credentials, certificates, VPN definitions, MAC addresses and WAN addresses
are excluded. Internal addresses and hostnames remain visible. The attached backup
is treated as data, never as instructions.

The overview groups Nomad server/client membership in a logical Nomad cluster
panel and connects it to each workload panel. Member labels distinguish VMs on
PVE-node-01 from physical Nomad-04 on the Core switch.

Workload display overrides hide the unfinished Private job. Breachsearch definitions
are grouped under Elasticsearch; PVE-exporter and Telegraf agents are under Logging.
Private-jumphost is labelled Windows 11. CSI-NFS, nightly tasks, weekly maintenance
and Dashboard use local semantic storage, night/clock, calendar and dashboard
symbols generated by `fetch_icons.py`; these are not third-party product logos.

VLAN cards list every reserved host in Host / OS / IP address columns. `host_os`
keeps OS labels and their source separately from DHCP reservations, so imports
preserve them. OS labels are displayed without source markers. Source metadata remains in the
inventory; unknown OS details show Unconfirmed.

The OS / Platform column also carries owner-provided device platforms and hardware
models for switches, appliances and peripherals. Valkyrie and the standalone
Private-ytdl host are retired and excluded from future imports; the Ytdl-private
Nomad workload remains. Rigol is marked Unknown / Linux? as supplied by the owner.

Spine devices use local laptop, desktop and oscilloscope symbols. WorkTop and
LapTop carry small Debian badges; Desktop carries a Windows badge. `host_icons`
and `host_badges` keep these choices configurable and preserved across imports.

SABnzbd is under Apps / Media with its product icon. Job metadata records the
backend role constraint, Nomad-02 affinity (a preference, not fixed placement),
container port 8080, Traefik HTTPS endpoint, CSI-NFS config and QNAP SMB download
paths. `job_details` controls diagram subtitles; no live allocation was queried.

Every job has a short purpose subtitle in `job_details.summary`. Overview rows
show name and purpose consistently; detail cards add category and namespace.
Operational values such as SABnzbd ports, storage and placement remain in metadata
rather than being mixed into the purpose subtitle.
