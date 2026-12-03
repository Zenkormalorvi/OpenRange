#!/usr/bin/env python3
"""Compare tests/compare.lua output with the Rust reference (tests/reference_rust.txt).
Usage: texlua tests/compare.lua . > /tmp/lua.txt && python3 tests/check.py /tmp/lua.txt"""
import sys
ref=[l.split() for l in open(__file__.rsplit('/',1)[0]+'/reference_rust.txt')]
lua=[l.split() for l in open(sys.argv[1])]
assert len(ref)==len(lua), (len(ref), len(lua))
worst=0.0
for r,l in zip(ref,lua):
    assert r[0]==l[0], (r[0], l[0])
    for a,b in zip(r[1:],l[1:]):
        a,b=float(a),float(b); worst=max(worst, abs(a-b)/max(1.0,abs(a)))
print("worst difference (relative, floor 1): %.3e" % worst)
sys.exit(0 if worst < 1e-8 else 1)
