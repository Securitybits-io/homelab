#!/usr/bin/env python3
"""Compact dark topology cards with shared SVG/PNG drawing primitives.

Inventory and cached logos are the source of truth. No runtime network access.
"""
import argparse
import base64
import html
import json
import math
from pathlib import Path
import re
import textwrap
import xml.etree.ElementTree as ET
import yaml
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parent
REPO=ROOT.parent.parent
BG='#0b111b'; PANEL='#111d2b'; INNER='#162538'; BORDER='#293e55'
TEXT='#e2edf8'; MUTED='#8ea6be'; CYAN='#4dd9ce'; BLUE='#68adff'; GOLD='#efbd67'
FONTS=Path('/usr/share/fonts/truetype/dejavu')

class Canvas:
    def __init__(self,w,h,title):
        self.w=w;self.h=h
        self.im=Image.new('RGB',(w,h),BG);self.d=ImageDraw.Draw(self.im)
        self.svg=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><title>{html.escape(title)}</title>']
        self.box(0,0,w,h,BG,BG,0)
        for x in range(20,w,28):
            for y in range(20,h,28):self.d.point((x,y),fill='#192331')
        self.svg.append('<defs><pattern id="dots" width="28" height="28" patternUnits="userSpaceOnUse"><circle cx="20" cy="20" r="0.6" fill="#192331"/></pattern></defs>'+f'<rect width="{w}" height="{h}" fill="url(#dots)"/>')
    def box(self,x,y,w,h,fill=PANEL,stroke=BORDER,r=14):
        self.svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}"/>')
        self.d.rounded_rectangle((x,y,x+w,y+h),r,fill,stroke,width=1)
    def text(self,x,y,s,size=18,color=TEXT,bold=False):
        font=ImageFont.truetype(str(FONTS/('DejaVuSans-Bold.ttf' if bold else 'DejaVuSans.ttf')),size)
        self.d.text((x,y),str(s),font=font,fill=color,anchor='lt')
        self.svg.append(f'<text x="{x}" y="{y+size}" font-family="DejaVu Sans,sans-serif" font-size="{size}" font-weight="{700 if bold else 400}" fill="{color}">{html.escape(str(s))}</text>')
    def icon(self,x,y,key,size=36):
        p=ROOT/'icons'/(key+'.png')
        self.box(x-3,y-3,size+6,size+6,'#e6edf5','#e6edf5',8)
        if p.exists():
            im=Image.open(p).convert('RGBA');im.thumbnail((size,size));self.im.paste(im,(int(x+(size-im.width)/2),int(y+(size-im.height)/2)),im)
            data=base64.b64encode(p.read_bytes()).decode()
            self.svg.append(f'<image x="{x}" y="{y}" width="{size}" height="{size}" href="data:image/png;base64,{data}"/>')
        else:
            self.text(x+5,y+size//5,'◇',max(12,size//2),'#27435c',True)
    def line(self,pts,color=CYAN,dashed=False):
        self.svg.append('<polyline points="'+' '.join(f'{x},{y}' for x,y in pts)+f'" fill="none" stroke="{color}" stroke-width="2"'+(' stroke-dasharray="6 6"' if dashed else '')+'/>')
        for (x1,y1),(x2,y2) in zip(pts,pts[1:]):
            if not dashed:self.d.line((x1,y1,x2,y2),color,2);continue
            length=math.hypot(x2-x1,y2-y1)
            for step in range(0,int(length),12):
                a=step/max(1,length);b=min(step+6,length)/max(1,length)
                self.d.line((x1+(x2-x1)*a,y1+(y2-y1)*a,x1+(x2-x1)*b,y1+(y2-y1)*b),color,2)
    def card(self,x,y,w,h,title,detail='',icon='server',accent=CYAN):
        self.box(x,y,w,h);self.box(x,y,4,h,accent,accent,2)
        self.icon(x+18,y+20,icon,36)
        self.text(x+70,y+17,title,19,bold=True)
        for i,line in enumerate(detail.split('\n')):self.text(x+70,y+48+i*23,line,14,MUTED)
    def save(self,out,name):
        svg=''.join(self.svg)+'</svg>';ET.fromstring(svg)
        (out/(name+'.svg')).write_text(svg);self.im.save(out/(name+'.png'))

def display(inv,name):
    return inv.get('display',{}).get(name,name[:1].upper()+name[1:])

def jobs(inv):
    groups={}
    for folder in sorted((REPO/'jobs').glob('hashilab-*')):
        group=[]
        for p in sorted(folder.rglob('*')):
            if not p.is_file() or not p.name.endswith(('.nomad','.nomad.hcl')):continue
            s=p.read_text();m=re.search(r'^\s*job\s+"([^"]+)"',s,re.M)
            if not m:continue
            if m[1] in inv.get('job_exclude',[]):continue
            allowed=inv.get('job_include',{}).get(folder.name)
            if allowed is not None and m[1] not in allowed:continue
            ns=re.search(r'^\s*namespace\s*=\s*"([^"]+)"',s,re.M)
            key=inv['job_icons'].get(m[1],m[1])
            if key.startswith('breachsearch-'):key='kibana' if 'kibana' in key else 'elasticsearch'
            if key.startswith('ytdl-'):key='youtube-dl'
            if key=='filebeat':key='elasticsearch'
            category=next((cat for cat,ids in inv.get('workload_categories',{}).items() if m[1] in ids),'Other')
            group.append({'details':inv.get('job_details',{}).get(m[1],{}),'category':category,'id':m[1],'icon':key,'namespace':ns[1] if ns else 'default','source':str(p.relative_to(REPO))})
        groups[folder.name]=group
    return groups

def header(c,title,date):
    c.text(40,28,'SECURITYBITS  /  HOMELAB',16,CYAN,True)
    c.text(40,64,title,34,bold=True)
    c.text(40,115,date+'   •   configuration snapshot',16,MUTED)

def service_panel(c,x,y,w,title,items,inv):
    categories={}
    for item in items:categories.setdefault(item['category'],[]).append(item)
    h=78+len(items)*36+len(categories)*32+sum(20 for i in items if i.get('details',{}).get('summary'))
    c.box(x,y,w,h);c.text(x+18,y+18,title.upper(),15,BLUE,True)
    c.text(x+18,y+44,f'{len(items)} definitions',13,MUTED)
    yy=y+78
    for category,entries in categories.items():
        c.text(x+18,yy,category,14,GOLD,True);yy+=30
        for item in entries:
            c.icon(x+20,yy,item['icon'],22)
            c.text(x+58,yy+1,display(inv,item['id']),13)
            if item.get('details',{}).get('summary'):
                c.text(x+58,yy+20,item['details']['summary'],11,MUTED);yy+=20
            yy+=36
    return h

def os_label(inv,name):
    info=inv.get('host_os',{}).get(name)
    if not info:return 'Unconfirmed'
    return info['name']

def vlan_height(network):
    return 137+max(1,len(network['hosts']))*33

def vlan_box(c,x,y,w,network,inv):
    h=vlan_height(network)
    c.box(x,y,w,h,stroke=network['color'])
    tag='Untagged' if network['vlan']=='untagged' else 'VLAN '+network['vlan']
    c.text(x+18,y+13,tag+' / '+network['name'],17,network['color'],True)
    c.text(x+18,y+45,network['subnet']+'  •  Gateway '+network['gateway'],13)
    osx=x+int(w*.43);ipx=x+int(w*.75)
    c.text(x+18,y+83,'Host',13,MUTED,True)
    c.text(osx,y+83,'OS / Platform',13,MUTED,True)
    c.text(ipx,y+83,'IP address',13,MUTED,True)
    c.line([(x+18,y+106),(x+w-18,y+106)],BORDER)
    for i,host in enumerate(network['hosts']):
        yy=y+117+i*33
        if i%2==0:c.box(x+10,yy-4,w-20,29,INNER,INNER,5)
        c.text(x+18,yy,display(inv,host['name']),13)
        os_text=os_label(inv,host['name'])
        os_size=min(13,int((ipx-osx-12)/(max(len(os_text),1)*0.62)))
        c.text(osx,yy,os_text,max(10,os_size),MUTED)
        c.text(ipx,yy,host['address'],13,network['color'])
    if not network['hosts']:c.text(x+18,y+117,'No static reservations in backup',13,MUTED)
    return h

def overview(inv,out,groups):
    lookup={h['name']:h['address'] for n in inv['networks'] for h in n['hosts']}
    def addr(name):
        addresses=list(dict.fromkeys(h['address'] for n in inv['networks'] for h in n['hosts'] if h['name']==name))
        return ' / '.join(addresses) if addresses else 'Address unconfirmed'
    paneltop=1690
    sizes=[78+len(items)*36+len(set(i['category'] for i in items))*32+sum(20 for i in items if i.get('details',{}).get('summary')) for items in groups.values()]
    sidebar_bottom=790+sum(vlan_height(n)+16 for n in inv['networks'])
    height=max(2240,paneltop+max(sizes,default=100)+110,sidebar_bottom+125)
    c=Canvas(2300,height,'Securitybits network and services')
    header(c,'Network & services',inv['meta']['date'])
    c.text(1600,43,'SOLID  owner-confirmed / configured',14,CYAN)
    c.text(1600,72,'VLAN colours identify separate networks',14,MUTED)
    c.line([(360,237),(520,237)])
    c.line([(1000,237),(1160,237)],CYAN)
    c.line([(1640,237),(1800,237)])
    # Softer external-network card; no device-style accent strip.
    c.box(40,180,320,112,INNER,BORDER,38)
    c.icon(62,211,'internet',46)
    c.text(127,204,'Internet',23,bold=True)
    c.text(127,242,'WAN / DHCP',14,MUTED)
    c.card(520,180,480,112,'Bifrost / pfSense','bce0 WAN  •  bce1 internal trunk','pfsense')
    c.card(1160,180,480,112,'Core switch','UnifiCore  •  10.0.0.5','unifi')
    c.card(1800,180,460,112,'Spine switch','Unifi-Spine  •  10.0.0.20','unifi')
    # Spine devices: owner-confirmed attachment, no switch-port claims.
    c.line([(2260,237),(2280,237),(2280,640)])
    for i,name in enumerate(inv['topology']['spine_devices']):
        y=335+i*89
        c.line([(2280,y+38),(2260,y+38)])
        c.card(1800,y,460,76,name,addr(name),inv['host_icons'].get(name,'server'))
        badge=inv.get('host_badges',{}).get(name)
        if badge:c.icon(1844,y+46,badge,15)
    # Physical attachments confirmed by owner.
    for x in [245,745,1245]:
        c.line([(1400,292),(1400,325),(x,325),(x,365)],CYAN)
    c.card(40,365,460,112,'UniFi Controller','Raspberry Pi  •  10.0.0.10','raspberry-pi',CYAN)
    c.card(540,365,460,300,inv['storage']['name'],'Nidhoggr  •  .11.241 / .11.242','qnap',CYAN)
    c.card(1040,365,480,112,'Wi-Fi / NanoHD','10.0.0.15  •  Core switch','unifi',CYAN)
    c.line([(560,455),(980,455)],BORDER)
    c.text(560,472,'SHARED FOLDERS',13,BLUE,True)
    for i,share in enumerate(inv['storage']['shares']):
        y=503+i*36
        c.box(558,y,424,29,INNER,INNER,6)
        c.box(570,y+8,15,12,'#263e55',BLUE,3)
        c.box(570,y+5,7,4,BLUE,BLUE,1)
        c.text(598,y+5,share,14)

    c.line([(1400,292),(1540,292),(1540,505),(1270,505),(1270,520)])
    c.card(1040,520,480,112,'Nomad-04 / Physical host',addr('nomad-04')+'  •  Core switch','nomad')
    # All owner-confirmed VMs are inside the single hypervisor panel.
    c.line([(1400,292),(1560,292),(1560,687),(760,687),(760,710)],CYAN)
    c.box(40,710,1480,480)
    c.icon(62,733,'proxmox',36);c.text(115,731,'PVE-node-01',25,bold=True)
    c.text(115,768,addr('pve-node-01')+'  •  Virtual machines confirmed by owner',15,MUTED)
    cluster_names=[inv['compute']['nomad_server']]+inv['compute']['nomad_clients']
    other_vms=[name for name in inv['compute']['vms'] if name not in cluster_names]
    for i,name in enumerate(other_vms):
        x=65+(i%3)*480;y=815+(i//3)*113
        label=display(inv,name)
        if name=='cloud-backup':label='Cloud-backup'
        extra=inv.get('host_details',{}).get(name,'')
        detail=addr(name)+('\n'+extra if extra else '')
        c.card(x,y,455,98,label,detail,inv['host_icons'].get(name,'server'),BLUE)
    # Logical cluster spans VM and physical membership without implying co-location.
    c.line([(760,1190),(760,1220)],BLUE)
    c.box(40,1220,1480,300,INNER,CYAN)
    c.icon(62,1240,'nomad',34);c.text(115,1238,'Nomad cluster',25,bold=True)
    c.text(115,1275,'Logical membership  •  Nomad-04 is physical; other members are VMs on PVE-node-01',15,MUTED)
    for i,name in enumerate(cluster_names):
        x=65+(i%3)*480;y=1320+(i//3)*90
        role='Server' if name==inv['compute']['nomad_server'] else 'Client'
        location='Physical / Core switch' if name in inv['compute'].get('physical_nomad_clients',[]) else 'VM / PVE-node-01'
        c.icon(x+10,y,'nomad',28)
        c.text(x+55,y,display(inv,name)+'  •  '+role,17,bold=True)
        c.text(x+55,y+26,addr(name)+'  •  '+location,13,MUTED)
    c.text(40,1550,'NOMAD WORKLOADS  /  EXAMPLE LOGICAL GROUPING',17,CYAN,True)
    c.text(40,1583,'Scheduled across eligible cluster clients  •  Placement remains dynamic',15,MUTED)
    # Cluster-to-workloads bus, with an arrow into each workload panel.
    c.line([(780,1520),(780,1535),(1540,1535),(1540,1645),(217,1645)],CYAN)
    for i,(folder,items) in enumerate(groups.items()):
        center=217+i*375
        c.line([(center,1645),(center,paneltop-7)],CYAN)
        c.line([(center-6,paneltop-14),(center,paneltop-7),(center+6,paneltop-14)],CYAN)
        service_panel(c,40+i*375,paneltop,355,folder.replace('hashilab-',''),items,inv)
    # Numeric VLAN order with untagged first.
    c.text(1600,740,'NETWORK SEGMENTS',18,CYAN,True)
    y=790
    for n in inv['networks']:
        y+=vlan_box(c,1600,y,660,n,inv)+16
    c.text(40,height-48,'Owner corrections supersede the pfSense backup. Job groups are documentation only; no deployments were changed.',14,MUTED)
    c.save(out,'homelab')

def details(inv,out,groups):
    # Dense supporting pages preserve all device addresses and job definitions.
    for page,start in enumerate(range(0,len(inv['networks']),3)):
        nets=inv['networks'][start:start+3]
        h=max(vlan_height(n) for n in nets)+265
        c=Canvas(2100,h,'Host inventory');header(c,'Hosts & VMs / '+str(page+1),inv['meta']['date'])
        for col,n in enumerate(nets):vlan_box(c,40+col*690,180,660,n,inv)
        c.text(40,h-48,'Unconfirmed means no OS / Platform information has been supplied.',14,MUTED)
        c.save(out,'hosts' if page==0 else f'hosts-{page+1}')
    for name,items in groups.items():
        columns=3;rows=math.ceil(len(items)/columns);c=Canvas(1500,max(500,260+rows*112),name)
        header(c,name.replace('hashilab-','').title()+' / job definitions',inv['meta']['date'])
        for i,item in enumerate(items):
            detail=item.get('details',{}).get('summary','')
            detail+='\n'+item['category']+' • Namespace: '+item['namespace']
            c.card(40+(i%columns)*480,185+(i//columns)*112,460,99,display(inv,item['id']),detail,item['icon'])
        c.save(out,'services-'+name.replace('hashilab-',''))
    names=inv['compute']['vms']
    c=Canvas(1500,220+math.ceil(len(names)/3)*130,'Virtual machines')
    header(c,'Virtual machines / PVE-node-01',inv['meta']['date'])
    lookup={h['name']:h['address'] for n in inv['networks'] for h in n['hosts']}
    for i,name in enumerate(names):c.card(40+(i%3)*480,185+(i//3)*130,460,105,display(inv,name),lookup.get(name,'Address unknown')+('\n'+inv['host_details'][name] if name in inv.get('host_details',{}) else ''),inv['host_icons'].get(name,'server'))
    c.save(out,'services')

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--inventory',type=Path,default=ROOT/'inventory.yaml');p.add_argument('--output',type=Path,default=ROOT/'out');a=p.parse_args()
    inv=yaml.safe_load(a.inventory.read_text());a.output.mkdir(parents=True,exist_ok=True);groups=jobs(inv)
    overview(inv,a.output,groups);details(inv,a.output,groups)
    (a.output/'jobs.json').write_text(json.dumps(groups,indent=2)+'\n')
    print('Rendered compact dark topology and eight supporting views (SVG/PNG).')

if __name__=='__main__':main()
