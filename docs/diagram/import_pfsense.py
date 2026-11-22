#!/usr/bin/env python3
"""Update only VLAN/interface topology and DHCP reservations from a local backup.

No credentials, certificates, firewall aliases, VPN definitions, MAC addresses or
WAN addresses are copied. Input config remains outside the repository.
"""
import argparse
import ipaddress
from pathlib import Path
import xml.etree.ElementTree as ET
import yaml

ROOT=Path(__file__).resolve().parent
COLORS=['#58a6ff','#bc8cff','#3fb950','#f0883e','#39c5cf','#e3b341','#f778ba','#a5b4fc','#c9d1d9']

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('config',type=Path)
    p.add_argument('--inventory',type=Path,default=ROOT/'inventory.yaml')
    p.add_argument('--date',required=True,help='Backup snapshot date, YYYY-MM-DD')
    a=p.parse_args()
    root=ET.parse(a.config).getroot()
    interfaces=root.find('interfaces')
    if interfaces is None:raise ValueError('No pfSense interfaces found')
    tags={v.findtext('vlanif'):v.findtext('tag') for v in root.findall('./vlans/vlan')}
    inv=yaml.safe_load(a.inventory.read_text())
    old={n['key']:n for n in inv.get('networks',[])}
    overrides=inv.get('import_overrides',{})
    nets=[]
    for iface in interfaces:
        if iface.tag=='wan':continue
        try:network=ipaddress.ip_network(f"{iface.findtext('ipaddr')}/{iface.findtext('subnet')}",strict=False)
        except ValueError:continue
        if not network.is_private:continue
        tag=tags.get(iface.findtext('if'),'untagged')
        if tag in overrides.get('excluded_vlans',[]):continue
        hosts=[{'name':m.findtext('hostname') or 'unnamed','address':m.findtext('ipaddr') or ''} for m in root.findall('./dhcpd/'+iface.tag+'/staticmap')]
        hosts=[h for h in hosts if h['name'] not in overrides.get('excluded_hosts',[])]
        for host in hosts:
            host['name']=overrides.get('rename_hosts',{}).get(host['name'],host['name'])
            host['icon']=inv.get('host_icons',{}).get(host['name'],'server')
        nets.append({'key':iface.tag,'vlan':tags.get(iface.findtext('if'),'untagged'),'name':iface.findtext('descr') or iface.tag,'subnet':str(network),'gateway':iface.findtext('ipaddr'),'color':old.get(iface.tag,{}).get('color',COLORS[len(nets)%len(COLORS)]),'hosts':hosts})
    nets.sort(key=lambda n:-1 if n['vlan']=='untagged' else int(n['vlan']))
    inv['networks']=nets
    inv['meta']['date']=a.date
    a.inventory.write_text(yaml.safe_dump(inv,sort_keys=False,allow_unicode=True))
    print(f'Imported {len(nets)} networks and {sum(len(n["hosts"]) for n in nets)} reservations; review curated equipment after import.')

if __name__=='__main__':main()
