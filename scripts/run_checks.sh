#!/usr/bin/env bash
# 一键运行 Godot 主力 Demo 的全部无头回归门禁。
# 本机、各个 AI、CI 都用这一个入口，保证大家跑的是同一套检查。
#
# 用法：
#   scripts/run_checks.sh                 # 跑全部
#   scripts/run_checks.sh battle actions  # 只跑指定门禁
# 环境变量：
#   GODOT=/path/to/godot   默认依次尝试 $GODOT、godot、/opt/homebrew/bin/godot
#   CHECK_TIMEOUT=600      单项超时秒数
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJ="$ROOT/demos/godot-cuihu"
GODOT="${GODOT:-$(command -v godot || echo /opt/homebrew/bin/godot)}"
CHECK_TIMEOUT="${CHECK_TIMEOUT:-600}"
ALL_CHECKS=(collision actions atmosphere qi-aura battle pixel-density camera audio dialogue-world luoyang luoyang-north luoyang-west luoyang-interiors luoyang-east wudang npc-sprites citizen-sprites meridian sect-loop wudang-sect wudang-enemy-sprites sect-panel battle-stages save scene-signs ink-ui dialogue-ui battle-ui foliage-lib portraits cutscene plants newbie village mountain-kit wudang-gate wudang-back wudang-wild wild-beasts breath wudang-alchemy wudang-rooms wudang-play wudang-time wudang-story wudang-skills equipment ward wuxing ally stamina statuses)
CHECKS=("${@:-${ALL_CHECKS[@]}}")
LOG_DIR="${LOG_DIR:-$ROOT/.check-logs}"
mkdir -p "$LOG_DIR"

if [ ! -x "$GODOT" ]; then
  echo "找不到 Godot 可执行文件：$GODOT（用 GODOT=/path/to/godot 指定）" >&2
  exit 2
fi
echo "Godot: $("$GODOT" --version)"

run_with_timeout() {
  if command -v timeout >/dev/null 2>&1; then timeout "$CHECK_TIMEOUT" "$@";
  elif command -v gtimeout >/dev/null 2>&1; then gtimeout "$CHECK_TIMEOUT" "$@";
  else "$@"; fi
}

# 脚本/着色器报错在无头模式下不一定会让退出码变红，所以另外扫一遍日志
scan_errors() {
  grep -E "SCRIPT ERROR|Parse Error|SHADER ERROR|Failed to load script|ERROR: .*(Cannot|Failed|Invalid)" "$1" | head -20
}

FAILED=()

echo "== import =="
run_with_timeout "$GODOT" --headless --path "$PROJ" --import >"$LOG_DIR/import.log" 2>&1
code=$?
errs="$(scan_errors "$LOG_DIR/import.log")"
if [ $code -ne 0 ] || [ -n "$errs" ]; then
  echo "✗ import (exit $code)"; [ -n "$errs" ] && echo "$errs"
  FAILED+=(import)
else
  echo "✓ import"
fi

for c in "${CHECKS[@]}"; do
  echo "== verify-$c =="
  log="$LOG_DIR/verify-$c.log"
  run_with_timeout "$GODOT" --headless --path "$PROJ" -- "--verify-$c" >"$log" 2>&1
  code=$?
  errs="$(scan_errors "$log")"
  # 每套门禁通过时都会打印 [XXX_VERIFY_PASS] All N ... passed，没有这行就算失败
  summary="$(grep -E "VERIFY_PASS\]" "$log" | tail -1)"
  if [ $code -ne 0 ] || [ -n "$errs" ] || [ -z "$summary" ]; then
    echo "✗ verify-$c (exit $code) ${summary}"
    [ -n "$errs" ] && echo "$errs"
    tail -15 "$log"
    FAILED+=("$c")
  else
    echo "✓ verify-$c ${summary}"
  fi
done

echo
if [ ${#FAILED[@]} -eq 0 ]; then
  echo "全部门禁通过。日志在 $LOG_DIR/"
  exit 0
else
  echo "未通过：${FAILED[*]}。日志在 $LOG_DIR/"
  exit 1
fi
