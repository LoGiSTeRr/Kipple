# slices.py <app>...: how much of each app is code for Intel. One line per app: name, version, what the main program is made for, size, code for Intel, code for Apple silicon, files with both.
# slices.py --files <app>: the ten biggest files with code for Intel.
import os, plistlib, struct, sys
X86, ARM = 0x01000007, 0x0100000C
def slices(p):
    try:
        with open(p, "rb") as f:
            h = f.read(8)
            if len(h) < 8: return []
            m = struct.unpack(">I", h[:4])[0]
            if m in (0xCAFEBABE, 0xCAFEBABF):
                n = struct.unpack(">I", h[4:])[0]
                if not 0 < n < 8: return []
                out = []
                for _ in range(n):
                    if m == 0xCAFEBABE: c, _s, _o, z, _a = struct.unpack(">IIIII", f.read(20))
                    else: c, _s, _o, z, _a, _r = struct.unpack(">IIQQII", f.read(32))
                    out.append((c, z))
                return out
            if struct.unpack("<I", h[:4])[0] == 0xFEEDFACF: return [(struct.unpack("<I", h[4:])[0], os.path.getsize(p))]
    except OSError: pass
    return []
def walk(app):
    for r, _d, fs in os.walk(app):
        for f in fs:
            p = os.path.join(r, f)
            if not os.path.islink(p): yield p, slices(p)
def kind(s): c = {a for a, _ in s}; return "Universal" if {X86, ARM} <= c else "Intel" if X86 in c else "Apple silicon" if ARM in c else "other"
def mb(n): return f"{n / 1e6:.1f}"
args = sys.argv[1:]; files = args[:1] == ["--files"]
for app in args[files:]:
    try: i = plistlib.load(open(app + "/Contents/Info.plist", "rb"))
    except Exception: i = {}
    total = sum(os.lstat(os.path.join(r, f)).st_blocks * 512 for r, _d, fs in os.walk(app) for f in fs)
    L = list(walk(app)); both = [(p, dict(s)) for p, s in L if kind(s) == "Universal"]
    if files:
        for p, s in sorted(both, key=lambda x: -x[1][X86])[:10]: print(f"   {mb(s[X86])} MB  {p[len(app) + 1:]}")
        continue
    x = sum(z for _p, s in L for c, z in s if c == X86); a = sum(z for _p, s in L for c, z in s if c == ARM)
    print(f"{os.path.basename(app)[:-4]} | {i.get('CFBundleShortVersionString', '?')} | {kind(slices(app + '/Contents/MacOS/' + i.get('CFBundleExecutable', '?')))} | {mb(total)} MB | Intel {mb(x)} | Apple silicon {mb(a)} | {len(both)} files with both", flush=True)
