#!/usr/bin/env python3
"""Naming and commenting coverage per image."""
import sys, os, glob, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']
print('%-10s %5s %6s %7s %7s %7s  %s'
      % ('image','rtns','named','cmted','blocks','gen-nm','uncommented'))
tot=tn=tb=tc=0
for n in ORDER:
    d='src/%s'%n
    if not os.path.isdir(d): continue
    mem,other,code=match.profile('build/%s.bin'%n)
    syms={}
    for line in open('%s/symbols.txt'%d):
        line=line.split(';')[0].split('#')[0].strip()
        if line:
            w=line.split()
            if len(w)>=2: syms[int(w[0],16)]=w[1]
    named=sum(1 for e in other if e in syms)
    blocks=0; noted=set()
    if os.path.exists('%s/notes.txt'%d):
        for l in open('%s/notes.txt'%d):
            if l.startswith('@'):
                blocks+=1
                try: noted.add(int(l[1:7].strip(),16))
                except ValueError: pass
    if os.path.exists('%s/extra.txt'%d):
        pass
    cmted=sum(1 for e in other if e in noted)
    src=open('%s/main.asm'%d).read()
    import re
    gen=len(set(re.findall(r'\b(?:sub|loc|dat|ram|tbl)_[0-9A-F]{2,4}\b',src)))
    print('%-10s %5d %6d %7d %7d %7d  %d'
          % (n,len(other),named,cmted,blocks,gen,len(other)-cmted))
    tot+=len(other); tn+=named; tb+=blocks; tc+=cmted
print()
print('totals: %d routines, %d named (%.0f%%), %d commented (%.0f%%), '
      '%d block comments'
      % (tot,tn,100*tn/tot,tc,100*tc/tot,tb))
