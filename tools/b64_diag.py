#!/usr/bin/env python3
"""CI helper: rebuild the distribution .p12 from the two base64 secret parts and verify it.

usage: b64_diag.py OUT_PATH EXPECTED_SHA256
Reads IOS_DIST_P12_A / IOS_DIST_P12_B from the environment. Prints only lengths, checksums and
positions (never the base64 content). If the decoded file does not match EXPECTED_SHA256, it tries
to undo a single stray run of up to 4 extra characters in either part (a copy/paste slip), and uses
the repaired value only when its checksum matches exactly.
"""
import base64
import binascii
import hashlib
import os
import re
import sys

out, expected = sys.argv[1], sys.argv[2].lower()


def clean(v):
    return re.sub(r"[^A-Za-z0-9+/=]", "", v)


def digest(b64):
    try:
        raw = base64.b64decode(b64, validate=True)
    except (binascii.Error, ValueError):
        return None, None
    return hashlib.sha256(raw).hexdigest(), raw



def repair_runs(a, b, expected):
    """Browser-typed secrets can gain a re-typed run of characters in each part. The DER header gives
    the true total length; assume each part was half of it and try removing one contiguous run from
    each part, accepting only an exact SHA-256 match. Returns (which, pos, n, raw) or None."""
    try:
        hdr = base64.b64decode(a[:8])
    except (binascii.Error, ValueError):
        return None
    if hdr[:2] != b"\x30\x82":
        return None
    total = ((hdr[2] << 8) | hdr[3]) + 4
    L = ((total + 2) // 3) * 4
    half = L // 2
    ea, eb = len(a) - half, len(b) - (L - half)
    print(f"run repair: expected base64 length {L}; extra A={ea} B={eb}")
    if ea < 0 or eb < 0 or half % 4:
        return None

    def cands(part, n):
        seen = set()
        for i in range(len(part) - n + 1):
            c = part[:i] + part[i + n:]
            if c in seen:
                continue
            seen.add(c)
            try:
                yield i, base64.b64decode(c, validate=True)
            except (binascii.Error, ValueError):
                continue

    bl = list(cands(b, eb))
    for i, ra in cands(a, ea):
        h0 = hashlib.sha256(ra)
        for j, rb in bl:
            h = h0.copy()
            h.update(rb)
            if h.hexdigest() == expected:
                print(f"::warning::repaired both parts: removed {ea} chars at A[{i}] and {eb} chars at B[{j}]; please re-save the secrets")
                return ("A+B", i, ea, ra + rb)
    return None


def analyse():
    """Safe structure report (lengths, positions, booleans only — never content)."""
    for name in ("IOS_DIST_P12_A", "IOS_DIST_P12_B"):
        rawv = os.getenv(name, "")
        c = clean(rawv)
        bad = [i for i, ch in enumerate(rawv) if not re.match(r"[A-Za-z0-9+/=]", ch)]
        print(f"{name}: raw={len(rawv)} clean={len(c)} removed={len(bad)} at {bad[:20]} starts_MII={c.startswith('MII')} '=' at {[i for i,ch in enumerate(c) if ch=='='][:10]}")
        reps = []
        for n in range(48, 7, -1):
            seen = {}
            for i in range(len(c) - n + 1):
                k = c[i:i + n]
                if k in seen:
                    reps.append((n, seen[k], i))
                    break
                seen[k] = i
            if reps:
                break
        print(f"  longest repeat (len, first, second): {reps}")
        if name.endswith("A") and c.startswith("MII"):
            hdr = base64.b64decode(c[:8])
            if hdr[0] == 0x30 and hdr[1] == 0x82:
                total = ((hdr[2] << 8) | hdr[3]) + 4
                print(f"  DER says p12 is {total} bytes -> base64 length {((total + 2) // 3) * 4}")
    a_, b_ = clean(os.getenv("IOS_DIST_P12_A", "")), clean(os.getenv("IOS_DIST_P12_B", ""))
    # where does A+B stop decoding into a consistent DER prefix? check A-start inside B and B-start inside A
    print(f"  B contains A[:16]: {a_[:16] in b_} at {b_.find(a_[:16])}; A contains B[:16]: {b_[:16] in a_} at {a_.find(b_[:16])}")
    print(f"  A contains B[-16:]: {b_[-16:] in a_}; B contains A[-16:]: {a_[-16:] in b_} at {b_.find(a_[-16:])}")


a, b = clean(os.getenv("IOS_DIST_P12_A", "")), clean(os.getenv("IOS_DIST_P12_B", ""))
print(f"part lengths: A={len(a)} B={len(b)}")
h, raw = digest(a + b)
print(f"decoded sha256: {h}")
if h != expected:
    found = None
    for which in ("A", "B"):
        part = a if which == "A" else b
        for n in range(1, 5):
            for i in range(len(part) - n + 1):
                fixed = part[:i] + part[i + n:]
                cand = fixed + b if which == "A" else a + fixed
                if len(cand) % 4:
                    continue
                hh, rr = digest(cand)
                if hh == expected:
                    found = (which, i, n, rr)
                    break
            if found:
                break
        if found:
            break
    if not found:
        found = repair_runs(a, b, expected)
    if not found:
        analyse()
        sys.exit("::error::p12 secret does not match the expected checksum and could not be repaired; re-save IOS_DIST_P12_A/B")
    which, i, n, raw = found
    print(f"::warning::repaired IOS_DIST_P12_{which}: removed {n} stray character(s) at position {i}; please re-save that secret")
with open(out, "wb") as f:
    f.write(raw)
print(f"wrote {out} ({len(raw)} bytes), sha256 OK")
