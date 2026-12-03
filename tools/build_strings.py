#!/usr/bin/env python3
"""OiOi ConfMap: generate Localizable.xcstrings / InfoPlist.xcstrings.
Source language zh-Hans; en, ja (strings_table.py) and ko, es, fr (strings_table_more.py) must all be
fully translated.
  python3 tools/build_strings.py          # 写文件
  python3 tools/build_strings.py --check  # CI：源码里的键 6 种语言都已翻译、占位符一致、文件已同步，否则返回 1
"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from strings_table import T, IGNORE, EXTRA, INFO_PLIST
from strings_table_more import M, INFO_PLIST_MORE
from extract_keys import collect

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(APP, "ConfMap", "Resources")
LOCALES = ["zh-Hans", "en", "ja", "ko", "es", "fr"]
PH = re.compile(r"%(?:\d+\$)?(?:lld|@|d)")


def unit(v):
    return {"stringUnit": {"state": "translated", "value": v}}


def row(k):
    en, ja = T[k]
    ko, es, fr = M[k]
    return dict(zip(LOCALES, (k, en, ja, ko, es, fr)))


def catalog(keys):
    strings = {}
    for k in sorted(keys):
        strings[k] = {"extractionState": "manual",
                      "localizations": {loc: unit(v) for loc, v in row(k).items()}}
    return {"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"}


def info_row(k):
    zh, en, ja = INFO_PLIST[k]
    ko, es, fr = INFO_PLIST_MORE[k]
    return dict(zip(LOCALES, (zh, en, ja, ko, es, fr)))


def info_catalog():
    strings = {}
    for k in INFO_PLIST:
        strings[k] = {"extractionState": "manual",
                      "localizations": {loc: unit(v) for loc, v in info_row(k).items()}}
    return {"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"}


def placeholders(s):
    return [p.split("$")[-1] if "$" in p else p[1:] for p in PH.findall(s)]


def verify_catalog(obj, name):
    """Every string has all 6 locales, state translated, non-empty value."""
    bad = []
    for k, v in obj["strings"].items():
        locs = v.get("localizations", {})
        for loc in LOCALES:
            u = locs.get(loc, {}).get("stringUnit", {})
            if u.get("state") != "translated" or not u.get("value", "").strip():
                bad.append((name, k, loc))
    return bad


def main():
    check = "--check" in sys.argv
    used = (collect() | EXTRA) - IGNORE
    missing = sorted(k for k in used if k not in T)
    missing_more = sorted(k for k in used if k in T and k not in M)
    unused = sorted(k for k in T if k not in used)
    extra_more = sorted(k for k in M if k not in T)
    bad_ph = []
    for k in T:
        if k not in M:
            continue
        ref = placeholders(k)
        for loc, v in row(k).items():
            if sorted(placeholders(v)) != sorted(ref) or v.count("%") != k.count("%"):
                bad_ph.append((k, loc))
    info_missing = sorted(set(INFO_PLIST) ^ set(INFO_PLIST_MORE))
    if missing:
        print("缺翻译的键（en/ja）：")
        for k in missing: print("  ", repr(k))
    if missing_more:
        print("缺翻译的键（ko/es/fr）：")
        for k in missing_more: print("  ", repr(k))
    if extra_more:
        print(f"（strings_table_more 中有 {len(extra_more)} 个多余键：{extra_more[:8]}）")
    if unused:
        print(f"（表中有 {len(unused)} 个键源码未使用：{unused[:8]}…）")
    if bad_ph:
        print("占位符不一致：", bad_ph)
    if info_missing:
        print("InfoPlist 键不全：", info_missing)
    if missing or missing_more or bad_ph or info_missing:
        return 1
    outputs = {
        os.path.join(RES, "Localizable.xcstrings"): catalog(used),
        os.path.join(RES, "InfoPlist.xcstrings"): info_catalog(),
    }
    rc = 0
    for path, obj in outputs.items():
        bad = verify_catalog(obj, os.path.basename(path))
        if bad:
            print("不完整：", bad[:10]); rc = 1
        text = json.dumps(obj, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
        if check:
            old = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
            if old != text:
                print("未同步：", path); rc = 1
            else:
                # the committed file itself must be complete too
                bad = verify_catalog(json.loads(old), os.path.basename(path))
                if bad:
                    print("已提交文件不完整：", bad[:10]); rc = 1
            print(f"{os.path.basename(path)}: {len(obj['strings'])} keys × {len(LOCALES)} locales ({', '.join(LOCALES)})")
        else:
            open(path, "w", encoding="utf-8").write(text)
            print("wrote", path, len(obj["strings"]), "keys ×", len(LOCALES), "locales")
    return rc


if __name__ == "__main__":
    sys.exit(main())
