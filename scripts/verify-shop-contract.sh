#!/usr/bin/env bash
# 视觉契约层回归基线（ticket 01）：用系统 Chrome 直接读纯 CSS 的计算样式。
# 不依赖 Next 构建，也不引入测试框架。红→绿都跑同一条命令。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
FIXTURE="file://${ROOT}/scripts/shop-contract-fixture.html"

dump="$("${CHROME}" --headless --disable-gpu --dump-dom "${FIXTURE}" 2>/dev/null)"

lines="$(printf '%s\n' "$dump" | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$lines" ]; then
  echo "FAIL harness produced no PASS/FAIL lines (fixture did not run)"
  lines="FAIL harness"
fi
printf '%s\n' "$lines"

# 类型阶断言：grep 即可，local config 的 role key 可能带引号也可能不带。
missing_roles=""
for role in title-1 title-2 title-3 title-4 body meta caption; do
  if ! grep -Eq "${role}\"?[[:space:]]*:" "$ROOT/tailwind.config.ts"; then
    missing_roles="${missing_roles} ${role}"
  fi
done
if [ -n "$missing_roles" ]; then
  echo "FAIL type scale roles missing in tailwind.config.ts:${missing_roles}"
  lines="${lines}
FAIL type scale"
else
  echo "PASS type scale roles present in tailwind.config.ts"
fi

if printf '%s\n' "$lines" | grep -q '^FAIL '; then
  echo "== shop visual contract: FAIL =="
  exit 1
fi
echo "== shop visual contract: PASS =="
exit 0
