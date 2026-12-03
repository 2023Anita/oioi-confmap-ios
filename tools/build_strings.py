#!/usr/bin/env python3
"""OiOi ConfMap: generate Localizable.xcstrings / InfoPlist.xcstrings (source zh-Hans; en, ja fully translated).
  python3 app/tools/build_strings.py          # 写文件
  python3 app/tools/build_strings.py --check  # CI：源码里的键都已翻译、文件已同步，否则返回 1
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from strings_table import T, IGNORE, EXTRA, INFO_PLIST
from extract_keys import collect

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(APP, "ConfMap", "Resources")


def unit(v):
    return {"stringUnit": {"state": "translated", "value": v}}


def catalog(keys):
    strings = {}
    for k in sorted(keys):
        en, ja = T[k]
        strings[k] = {"extractionState": "manual",
                      "localizations": {"zh-Hans": unit(k), "en": unit(en), "ja": unit(ja)}}
    return {"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"}


def info_catalog():
    strings = {}
    for k, (zh, en, ja) in INFO_PLIST.items():
        strings[k] = {"extractionState": "manual",
                      "localizations": {"zh-Hans": unit(zh), "en": unit(en), "ja": unit(ja)}}
    return {"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"}


def main():
    check = "--check" in sys.argv
    used = (collect() | EXTRA) - IGNORE
    missing = sorted(k for k in used if k not in T)
    unused = sorted(k for k in T if k not in used)
    bad = [k for k, (en, ja) in T.items() if k.count("%") != en.count("%") or k.count("%") != ja.count("%")]
    if missing:
        print("缺翻译的键：")
        for k in missing: print("  ", repr(k))
    if unused:
        print(f"（表中有 {len(unused)} 个键源码未使用：{unused[:8]}…）")
    if bad:
        print("占位符数量不一致：", bad)
    if missing or bad:
        return 1
    outputs = {
        os.path.join(RES, "Localizable.xcstrings"): catalog(used),
        os.path.join(RES, "InfoPlist.xcstrings"): info_catalog(),
    }
    rc = 0
    for path, obj in outputs.items():
        text = json.dumps(obj, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
        if check:
            old = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
            if old != text:
                print("未同步：", path); rc = 1
        else:
            open(path, "w", encoding="utf-8").write(text)
            print("wrote", path, len(obj["strings"]), "keys")
    return rc


if __name__ == "__main__":
    sys.exit(main())
