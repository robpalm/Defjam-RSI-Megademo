#!/usr/bin/env python3
"""Regenerate the address-verified active-instruction listings (requires IRA).
These are analytical listings, not the assembled Refined source.
"""
from pathlib import Path
import re,struct,json,hashlib,subprocess
ROOT=Path(__file__).resolve().parents[1]
G=ROOT/'analysis/generated'
G.mkdir(parents=True,exist_ok=True)
import sys
if not (G/'payload.raw').exists():
 subprocess.run([sys.executable,str(ROOT/'tools/analyze-megademo.py')],cwd=ROOT,check=True)
b=(G/'payload.raw').read_bytes()
assert hashlib.sha256(b).hexdigest()=='354b746336f1ff21e7bfbb185b5f5bd7048eacc311b16f8dc025fb1bd8bd1b3c'
for stem,addr,size in [('part-28000',0x28000,0x2000),('part-48800',0x48800,0x1800),
                       ('part-4a000',0x4a000,0x1000),('main',0x4b000,0x1000),
                       ('part-4c000',0x4c000,0x1000),('part-4d000',0x4d000,0x1000),
                       ('part-4e000',0x4e000,0x2000)]:
 (G/(stem+'.raw')).write_bytes(b[addr-0x28000:addr-0x28000+size])
 subprocess.run(['ira','-BINARY',f'-OFFSET=${addr:X}','-A',str(G/(stem+'.raw')),str(G/(stem+'.asm'))],check=True,cwd=G)

files=['part-28000','part-48800','part-4a000','main','part-4c000','part-4d000','part-4e000']
allins={}
for f in files:
 lines=(G/(f+'.asm')).read_text().splitlines(); syms={}; ins=[]; pending=[]
 for line in lines:
  m=re.match(r'^(\w+)\s+EQU\s+\$([0-9a-fA-F]+)',line)
  if m: syms[m[1]]=int(m[2],16)
  m=re.match(r'^(\w+):',line)
  if m: pending.append(m[1])
  m=re.match(r'^\s+(\S+)\s*(.*?)\s*;([0-9a-f]+)(?::\s*([0-9a-f]+))?\s*$',line)
  if m:
   mn,op,addr,hx=m.groups(); addr=int(addr,16)
   for label in pending: syms[label]=addr
   pending=[]
   if hx and len(hx)%4==0:
    raw=bytes.fromhex(hx)
    if b[addr-0x28000:addr-0x28000+len(raw)]==raw: ins.append((addr,mn,op,raw))
 for addr,mn,op,raw in ins: allins[addr]=(f,mn,op,raw,syms)
def resolve(text,syms):
 text=text.removesuffix('(PC)').removesuffix('.L').removesuffix('.W')
 m=re.fullmatch(r'(\w+)(?:([+-])(\d+))?',text)
 if m and m[1] in syms:
  val=syms[m[1]]
  if m[2]: val+=int(m[3])*(1 if m[2]=='+' else -1)
  return val
 if text.startswith('$'):
  try:return int(text[1:],16)
  except:return None
def candidates(addr,raw,op,syms):
 refs=set()
 for m in re.finditer(r'\$[0-9a-fA-F]+|\b(?:EXT|LAB)_[0-9A-Fa-f]+(?:[+-]\d+)?',op):
  v=resolve(m[0],syms)
  if v is not None and 0x28000<=v<=0x80000: refs.add(v)
 rel=[]
 for j in range(2,len(raw)-3,2):
  v=struct.unpack_from('>I',raw,j)[0]
  if v in refs: rel.append((addr+j,v))
 return rel
manual={0x292ca:("BTST","#14,2(A6)",bytes.fromhex("082e000e0002")),0x28238:("BSR.W","$292ca",bytes.fromhex("61001090")),0x282d6:("BSR.W","$292ca",bytes.fromhex("61000ff2")),0x490b8:("BTST","#14,2(A6)",bytes.fromhex("082e000e0002")),0x4a352:("BTST","#15,$4a3ea",bytes.fromhex("0839000f0004a3ea")),0x4d7c8:("BTST","#14,2(A6)",bytes.fromhex("082e000e0002")),0x4d7fc:("BTST","#15,4(A0)",bytes.fromhex("0828000f0004")),0x4ed76:("BTST","#0,$4ea80",bytes.fromhex("083900000004ea80"))}
for a,(mn,op,raw) in manual.items():
 assert b[a-0x28000:a-0x28000+len(raw)]==raw,hex(a)
 allins[a]=("manual",mn,op,raw,{})
roots=[0x28000,0x48800,0x4a000,0x4c000,0x4d000,0x4e000,0x4b822,0x4b0e4,0x4b1f4,0x490c2,0x4d7d2,
0x48f3e,0x4918e,0x49194,0x48f96,0x49054,0x48ff8,0x48e6a,0x48f04,0x49138,0x490d6,
0x4d626,0x4d8b8,0x4d8be,0x4d67e,0x4d750,0x4d6f4,0x4d552,0x4d5ec,0x4d862,0x4d2f6]
todo=roots.copy(); seen=set(); missing=set(); dynamic=set(); invalid=set()
while todo:
 a=todo.pop()
 if a in seen:continue
 seen.add(a)
 if a not in allins: missing.add(a);continue
 f,mn,op,raw,syms=allins[a]
 if mn.startswith('DC.'):invalid.add(a); continue
 base=mn.split('.')[0]
 if base in ('RTS','RTR','RTE','ILLEGAL','STOP'):continue
 if base in ('BRA','BSR','JMP','JSR') or base.startswith('DB') or base in ('BHI','BLS','BCC','BCS','BHS','BLO','BNE','BEQ','BVC','BVS','BPL','BMI','BGE','BLT','BLE'):
  target=resolve(op.split(',')[-1],syms)
  if target is not None:todo.append(target)
  else: dynamic.add((a,mn,op))
  if base in ('BRA','JMP'):continue
 todo.append(a+len(raw))
rels=[]
for a in sorted(seen):
 if a not in allins:continue
 f,mn,op,raw,syms=allins[a]
 for pos,val in candidates(a,raw,op,syms): rels.append((pos,val,mn,op))
print('missing',list(map(hex,sorted(missing))),'dynamic',sorted(dynamic),'invalid',list(map(hex,sorted(invalid))),'relocations',len(rels),'instructions',len(seen))
(G/'graph.json').write_text(json.dumps({"relocs":rels,"seen":[(a,*allins[a][:3],allins[a][3].hex()) for a in sorted(seen) if a in allins]},indent=2))

# Resolve generic IRA symbols to original addresses; data remains omitted.
out=G/'recovered'
out.mkdir(exist_ok=True)
regions=[
 ('01-title-and-stars',0x4a000,0x4b000,'Opening scanline scaling, sprite-star setup'),
 ('02-lettering-and-scroll',0x4c000,0x4d000,'Animated lettering and bidirectional scroller'),
 ('03-sword-and-logo',0x4d000,0x4e000,'Sword/logo Blitter descriptors'),
 ('04-wireframe-and-scroll',0x4e000,0x50000,'Wireframe and scrolling text'),
 ('05-rotating-logo',0x48800,0x4a000,'Rotating logo letters and starfield'),
 ('06-closing-globe',0x28000,0x2a000,'Closing wireframe globe and text pages'),
 ('intertitle',0x4b822,0x4c000,'Repeated MEGADEMO transition'),
 ('music-replay',0x4b0e4,0x4b822,'Music init, tick and replay state access')
]
for name,lo,hi,description in regions:
 lines=['; '+description,'; Historical-address verified IRA listing, data omitted.',
        '; Analysis only: active runtime uses the patched compatibility bank.',
        '; Axxxxx labels are historical locations, not absolute runtime addresses.','']
 for a in sorted(seen):
  if not lo<=a<hi or a not in allins:continue
  f,mn,op,raw,syms=allins[a]
  def symbol(m):
   value=resolve(m[0],syms)
   return f'$%08X'%value if value is not None else m[0]
  op=re.sub(r'\b(?:EXT|LAB)_[0-9A-Fa-f]+(?:[+-]\d+)?',symbol,op)
  lines.append(f'A{a:05X}:  {mn:10} {op:38} ; {raw.hex()}')
 (out/(name+'.asm')).write_text('\n'.join(lines)+'\n')
if missing:raise ValueError('Unresolved active instructions: '+str(sorted(missing)))
