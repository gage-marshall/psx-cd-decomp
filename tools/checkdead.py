#!/usr/bin/env python3
"""Regression test: every range in a deadcode.txt must still be unreachable.

Run after any change to the sweeper, the dispatch-table follower or the
symbol set.  A block that becomes reachable means either the sweeper found
a path that was always there - in which case the "dead" claim was wrong and
the comment must go - or the analysis broke.
"""
import sys, os, subprocess
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
img, deadfile = sys.argv[1], sys.argv[2]
syms = deadfile.replace('deadcode.txt', 'symbols.txt')
spans = []
for line in open(deadfile):
    line = line.split('#')[0].strip()
    if line:
        rng, _, name = line.partition(' ')
        spans.append('%s:%s' % (rng, name.strip()))
cmd = [sys.executable, '-I', os.path.join(ROOT, 'tools', 'audit.py'), img,
       '--symbols', syms]
for s in spans:
    cmd += ['--span', s]
out = subprocess.run(cmd, capture_output=True, text=True).stdout
bad = [l for l in out.splitlines() if 'claim is wrong' in l]
names = [l for l in out.splitlines() if l.startswith('===')]
print('  %d declared-dead ranges checked' % len(spans))
if bad:
    print('  FAIL: %d are reachable' % len(bad))
    for l in out.splitlines():
        if l.startswith('===') or 'claim is wrong' in l or 'transfers in' in l:
            print('   ', l)
    sys.exit(1)
print('  all still unreachable')
