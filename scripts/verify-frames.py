"""Audit RGB8 P6 captures locally. A pixel change is not proof of gameplay."""
import argparse, hashlib, json, re, struct, sys, zlib
from pathlib import Path
header=re.compile(rb'P6(?:\s+|#[^\n]*\n)+(\d+)(?:\s+|#[^\n]*\n)+(\d+)(?:\s+|#[^\n]*\n)+255(?:\r\n|\s)')
def parse(raw):
    m=header.match(raw[:4096])
    if not m: raise ValueError('not an RGB8 P6 header')
    w,h=map(int,m.groups())
    pix=raw[m.end():]
    if not (0<w<=4096 and 0<h<=4096 and len(pix)==3*w*h): raise ValueError('invalid dimensions or raster length')
    return w,h,pix
def chunk(tag,s):
    return struct.pack('>I',len(s))+tag+s+struct.pack('>I',zlib.crc32(tag+s))
def png(w,h,pix):
    s=b''.join(b'\0'+pix[y*w*3:(y+1)*w*3] for y in range(h))
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(s))+chunk(b'IEND',b'')
def read(p):
    if p.stat().st_size>52_000_000: raise ValueError('file too large')
    return parse(p.read_bytes())
def main():
    a=argparse.ArgumentParser(description=__doc__); a.add_argument('input',type=Path); a.add_argument('output',type=Path); a.add_argument('--reference',type=Path); args=a.parse_args()
    files=sorted(args.input.glob('frame-*.ppm')) if args.input.is_dir() else [args.input]
    if not files: a.error('no captures')
    ref=read(args.reference) if args.reference else None
    args.output.mkdir(parents=True,exist_ok=False)
    seen={}; rows=[]; bad=False
    for p in files:
        r={'file':p.name}; rows.append(r)
        try:
            w,h,b=read(p); key=(w,h,hashlib.sha256(b).hexdigest())
            if key in seen: r.update(duplicate_of=seen[key]); continue
            seen[key]=p.name
            # Count black triplets, not black bytes or rolling triplets.
            black=sum(x==(0,0,0) for x in struct.iter_unpack('BBB',b))
            r.update(width=w,height=h,nonblack=w*h-black,reference_match=(ref==(w,h,b)) if ref else None)
            (args.output/(p.stem+'.png')).write_bytes(png(w,h,b))
        except (ValueError,OSError) as e: r['error']=str(e); bad=True
    (args.output/'report.json').write_text(json.dumps(rows,indent=2))
    print(len(files),'captures;',len(seen),'unique;',sum('error' in r for r in rows),'bad')
    return int(bad)
if __name__=='__main__': sys.exit(main())
