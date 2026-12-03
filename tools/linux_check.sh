#!/usr/bin/env bash
# 在没有 Xcode 的 Linux 上校验：
#   1) Core（纯 Foundation：模型、时区/倒计时、筛选、聚类布局、提醒/实时活动/时间轴计划、收藏合并、小组件快照）+ 全部单元测试 编译并运行；
#   2) 全部 App Swift 源文件 swiftc -parse 语法检查（SwiftUI / SceneKit / UIKit 无法在 Linux 类型检查）。
# 用法：SWIFT_BIN=/path/to/swift/usr/bin app/tools/linux_check.sh
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
[ -n "${SWIFT_BIN:-}" ] && export PATH="$SWIFT_BIN:$PATH"
WORK="${TMPDIR:-/tmp}/confmap-linux-check"
rm -rf "$WORK"; mkdir -p "$WORK/Tests/ConfMapTests" "$WORK/Tests/ConfMap/Resources"
cp "$APP"/ConfMapTests/*.swift "$WORK/Tests/ConfMapTests/"
cp "$APP/ConfMap/Resources/all.json" "$APP/ConfMap/Resources/meta.json" "$WORK/Tests/ConfMap/Resources/"
# XCTest 在 Linux 上没有自动发现：从源码生成 XCTMain 入口
python3 - "$WORK/Tests/ConfMapTests" > "$WORK/main.swift" <<'PY'
import re, sys, glob, os
cases = []
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.swift"))):
    src = open(f, encoding="utf-8").read()
    for m in re.finditer(r"final class (\w+): XCTestCase \{(.*?)\n\}\n", src, re.S):
        tests = re.findall(r"func (test\w+)\(\) (?:throws )?\{", m.group(2))
        cases.append((m.group(1), tests))
print("import XCTest")
for c, ts in cases:
    print(f"extension {c} {{ static var allTests: [(String, ({c}) -> () throws -> Void)] {{ [" +
          ", ".join(f'("{t}", {t})' for t in ts) + "] } }")
print("XCTMain([" + ", ".join(f"testCase({c}.allTests)" for c, _ in cases) + "])")
PY
echo "== compile Core + tests (warnings as errors)"
find "$APP/ConfMap/Core" -name '*.swift' > "$WORK/files.txt"
ls "$WORK"/Tests/ConfMapTests/*.swift >> "$WORK/files.txt"
echo "$WORK/main.swift" >> "$WORK/files.txt"
swiftc -module-name ConfMapLinuxCheck -warnings-as-errors -enable-testing \
  $(cat "$WORK/files.txt" | tr '\n' ' ') -o "$WORK/run-tests" 2>&1 | grep -v "LOAD segment" || true
test -x "$WORK/run-tests"
echo "== run tests"
"$WORK/run-tests" 2>&1 | grep -E "error|failed|Executed|skipped" || true
"$WORK/run-tests" >/dev/null 2>&1 && echo "TESTS OK" || { echo "TESTS FAILED"; exit 1; }
echo "== swiftc -parse (all app sources)"
find "$APP/ConfMap" "$APP/ConfMapWidgets" "$APP/Shared" -name '*.swift' -print0 | xargs -0 swiftc -parse
echo "parse OK: $(find "$APP/ConfMap" "$APP/ConfMapWidgets" "$APP/Shared" -name '*.swift' | wc -l) files"
