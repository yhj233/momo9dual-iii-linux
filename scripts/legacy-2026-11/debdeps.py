#!/usr/bin/env python3
"""Estimate install closure size for a Debian package using the Packages index."""
import bz2, gzip, lzma, sys, urllib.request, os

IDX = "/tmp/Packages_armhf.xz"
URL = "http://deb.debian.org/debian/dists/bookworm/main/binary-armhf/Packages.xz"


def load_index():
    if not os.path.exists(IDX):
        print("downloading index...", file=sys.stderr)
        urllib.request.urlretrieve(URL, IDX)
    raw = lzma.open(IDX, "rt", encoding="utf-8", errors="replace")
    pkgs = {}
    cur = {}
    for line in raw:
        line = line.rstrip("\n")
        if not line:
            if "Package" in cur:
                pkgs[cur["Package"]] = cur
            cur = {}
            continue
        if line[0] in " ":
            continue
        if ": " in line:
            k, v = line.split(": ", 1)
            cur[k] = v
    if "Package" in cur:
        pkgs[cur["Package"]] = cur
    return pkgs


def parse_deps(field):
    out = []
    for group in field.split(","):
        group = group.strip()
        if not group:
            continue
        # pick the first alternative
        first = group.split("|")[0].strip()
        name = first.split()[0].split("(")[0].strip()
        if name:
            out.append(name)
    return out


def closure(pkgs, roots, with_recommends):
    seen = set()
    queue = list(roots)
    missing = set()
    total = 0
    while queue:
        name = queue.pop()
        if name in seen:
            continue
        seen.add(name)
        p = pkgs.get(name)
        if p is None:
            missing.add(name)
            continue
        total += int(p.get("Installed-Size", "0") or 0)
        deps = parse_deps(p.get("Pre-Depends", "")) + parse_deps(p.get("Depends", ""))
        if with_recommends:
            deps += parse_deps(p.get("Recommends", ""))
        queue.extend(deps)
    return seen, missing, total


def main():
    pkgs = load_index()
    base = set()
    try:
        with open("/root/bw/var/lib/dpkg/status", encoding="utf-8", errors="replace") as f:
            for line in f:
                if line.startswith("Package: "):
                    base.add(line.split(": ", 1)[1].strip())
    except FileNotFoundError:
        pass
    for target in ("phosh", "plasma-mobile"):
        for rec in (False, True):
            seen, missing, kb = closure(pkgs, [target], rec)
            extra = seen - base
            extra_kb = sum(int(pkgs[n].get("Installed-Size", "0") or 0) for n in extra if n in pkgs)
            tag = "+rec" if rec else "-rec"
            print(f"{target:15s} {tag:5s} pkgs={len(extra):3d}  size={extra_kb/1024:7.1f} MB  unresolved={len(missing)}")
            if missing and len(missing) < 8:
                print("    missing:", " ".join(sorted(missing)))


if __name__ == "__main__":
    main()
