#!/usr/bin/env python3
"""Cache branded PNGs from homarr-labs/dashboard-icons; never run during builds."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import urllib.request
from PIL import Image, ImageDraw
import yaml

ROOT=Path(__file__).resolve().parent
SOURCE='https://raw.githubusercontent.com/homarr-labs/dashboard-icons/main/png/{}.png'

def builtin_icon(kind,target):
    """Neutral semantic symbols for jobs without an established application logo."""
    im=Image.new('RGBA',(256,256));d=ImageDraw.Draw(im)
    ink='#254d70';accent='#258aa0';gold='#e3a943'
    if kind=='storage':
        for y in [58,112,166]:
            d.rounded_rectangle((35,y,221,y+40),9,fill=ink)
            d.ellipse((184,y+13,198,y+27),fill='#71ded0')
            d.line((52,y+20,148,y+20),fill='#dfeaf3',width=5)
    elif kind=='nightly':
        d.ellipse((30,22,174,166),fill=ink)
        d.ellipse((75,8,192,125),fill='#e6edf5')
        d.ellipse((106,106,232,232),fill=accent)
        d.ellipse((120,120,218,218),fill='#e6edf5')
        d.line((169,133,169,169,193,184),fill=ink,width=8)
    elif kind=='maintenance':
        d.rounded_rectangle((30,45,222,225),14,fill=ink)
        d.rectangle((30,78,222,95),fill=gold)
        for x in [72,180]:d.rounded_rectangle((x-7,23,x+7,65),5,fill=accent)
        for x,y in [(69,122),(128,122),(187,122),(69,177),(128,177)]:
            d.rounded_rectangle((x-12,y-12,x+12,y+12),4,fill='#e6edf5')
        d.line((165,174,180,191,212,152),fill='#71ded0',width=10)
    elif kind=='dashboard':
        d.rounded_rectangle((25,35,231,220),12,fill=ink)
        d.rectangle((38,50,218,76),fill=accent)
        for box in [(40,91,115,204),(130,91,216,136),(130,150,216,204)]:
            d.rounded_rectangle(box,6,fill='#dfeaf3')
    elif kind=='internet':
        # Cloud silhouette with a small globe: external network, not a host.
        for box in [(27,95,118,186),(65,44,183,162),(133,78,229,183)]:
            d.ellipse(box,fill=ink)
        d.rounded_rectangle((57,113,204,186),20,fill=ink)
        d.ellipse((88,105,168,185),fill=accent,outline='#dfeaf3',width=4)
        d.ellipse((109,108,147,182),outline='#dfeaf3',width=3)
        d.line((91,145,165,145),fill='#dfeaf3',width=3)
        d.arc((91,118,165,159),0,180,fill='#dfeaf3',width=3)
    elif kind=='laptop':
        d.rounded_rectangle((42,36,214,170),12,fill=ink)
        d.rounded_rectangle((53,47,203,157),5,fill=accent)
        d.line((69,137,105,101,132,120,179,72),fill='#71ded0',width=7)
        d.polygon([(42,176),(214,176),(241,212),(15,212)],fill=ink)
        d.rounded_rectangle((93,181,163,194),4,fill='#b9cedd')
    elif kind=='desktop':
        d.rounded_rectangle((20,45,173,167),10,fill=ink)
        d.rounded_rectangle((30,55,163,151),4,fill=accent)
        d.rectangle((87,166,107,196),fill=ink)
        d.rounded_rectangle((58,195,137,207),5,fill=ink)
        d.rounded_rectangle((184,30,236,211),8,fill=ink)
        d.line((197,54,222,54),fill='#b9cedd',width=5)
        d.ellipse((202,174,217,189),fill='#71ded0')
    elif kind=='oscilloscope':
        d.rounded_rectangle((17,48,239,209),15,fill=ink)
        d.rounded_rectangle((29,65,167,173),5,fill='#123044')
        for x in range(42,166,24):d.line((x,68,x,170),fill='#2e5468',width=2)
        for y in range(82,172,22):d.line((32,y,164,y),fill='#2e5468',width=2)
        d.line((34,133,57,133,69,91,91,154,113,98,134,133,160,133),fill='#71ded0',width=6)
        for x,y in [(191,82),(218,82),(191,120),(218,120)]:d.ellipse((x-8,y-8,x+8,y+8),fill=gold)
        for x in [47,86,125,192]:d.ellipse((x-7,186,x+7,200),fill=accent)
        d.rounded_rectangle((47,207,75,222),3,fill=ink)
        d.rounded_rectangle((181,207,209,222),3,fill=ink)
    else:raise ValueError('Unknown built-in icon: '+kind)
    im.save(target)

def fetch(item,force=False):
    key,name=item
    target=ROOT/'icons'/(key+'.png')
    if name.startswith('builtin:'):
        builtin_icon(name.split(':',1)[1],target)
        return key,None
    if target.exists() and not force:return key,None
    try:
        req=urllib.request.Request(SOURCE.format(name),headers={'User-Agent':'Securitybits-Homelab-diagram'})
        with urllib.request.urlopen(req,timeout=30) as response:data=response.read()
        import io
        im=Image.open(io.BytesIO(data));im.verify()
        im=Image.open(io.BytesIO(data)).convert('RGBA');im.thumbnail((256,256))
        canvas=Image.new('RGBA',(256,256));canvas.alpha_composite(im,((256-im.width)//2,(256-im.height)//2))
        canvas.save(target)
        return key,None
    except Exception as exc:return key,str(exc)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--force',action='store_true');a=p.parse_args()
    inv=yaml.safe_load((ROOT/'inventory.yaml').read_text())
    (ROOT/'icons').mkdir(exist_ok=True)
    with ThreadPoolExecutor(max_workers=6) as pool:
        results=list(pool.map(lambda item:fetch(item,a.force),inv['icons'].items()))
    for key,error in results:
        if error: print(f'{key}: unavailable ({error}); renderer will use a generic fallback')
    print(f'{sum(error is None for _,error in results)}/{len(results)} icon assets available')

if __name__=='__main__':main()
