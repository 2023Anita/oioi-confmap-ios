#!/usr/bin/env python3
"""After `xcodegen generate`: make sure ConfMap.xcodeproj lists every app language in knownRegions
(XcodeGen derives knownRegions from .lproj folders; String Catalog languages are not always picked up,
and Xcode only builds catalog languages the project knows).
  python3 tools/known_regions.py            # patch ConfMap.xcodeproj/project.pbxproj in place
  python3 tools/known_regions.py --check    # exit 1 if a language is missing
"""
import os, re, sys

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBX = os.path.join(APP, "ConfMap.xcodeproj", "project.pbxproj")
REGIONS = ["Base", "zh-Hans", "en", "ja", "ko", "es", "fr"]


def fmt(r):
    return f'"{r}"' if re.search(r"[^A-Za-z0-9_]", r) else r


def main():
    src = open(PBX, encoding="utf-8").read()
    m = re.search(r"knownRegions = \((.*?)\);", src, re.S)
    if not m:
        print("knownRegions not found in", PBX); return 1
    have = [x.strip().strip('"') for x in m.group(1).split(",") if x.strip()]
    missing = [r for r in REGIONS if r not in have]
    print("knownRegions:", have, "missing:", missing)
    if "--check" in sys.argv:
        return 1 if missing else 0
    if missing:
        allr = have + missing
        body = "\n" + "".join(f"\t\t\t\t{fmt(r)},\n" for r in allr) + "\t\t\t"
        src = src[:m.start(1)] + body + src[m.end(1):]
        open(PBX, "w", encoding="utf-8").write(src)
        print("patched →", allr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
