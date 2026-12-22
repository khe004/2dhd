#!/usr/bin/env bash
# 用 agy（Gemini Neon）只读审查一个 PR，报告写到本地文件，不会自动发评论。
#
# 用法：tools/agy/review_pr.sh <PR 编号> ["本次特别注意的地方"]
# 环境变量：
#   AGY_MODEL=gemini-4-neon-high   Kai 指定用 Neon，不要自己换别的模型
#   AGY_TIMEOUT=40m                单次审查的时间上限
#   OUT_DIR=.check-logs/agy        报告目录（不进 git）
set -euo pipefail

PR="${1:?用法：tools/agy/review_pr.sh <PR 编号> [特别注意]}"
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "PR 编号必须是纯数字：$PR" >&2; exit 2; }
EXTRA="${2:-无}"
MODEL="${AGY_MODEL:-gemini-4-neon-high}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
OUT_DIR="${OUT_DIR:-$ROOT/.check-logs/agy}"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
OUT="$OUT_DIR/pr$PR"
cd "$ROOT"

IFS=$'\t' read -r BASE HEAD_SHA TITLE < <(gh pr view "$PR" --json baseRefName,headRefOid,title -q '[.baseRefName,.headRefOid,.title]|@tsv')
git fetch -q origin "+refs/heads/$BASE:refs/remotes/origin/$BASE" "refs/pull/$PR/head"

# 独立目录，检出 PR 的 head，不碰别人的工作目录
# 用 pwd -P 取真实路径：macOS 的 TMPDIR 带尾斜杠，/var 又是 /private/var 的链接，后面去本机路径要对得上
TMP_DIR="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/agy-pr$PR.XXXXXX")" && pwd -P)"
WT="$TMP_DIR/repo"
cleanup() {
  git -C "$ROOT" worktree remove --force "$WT" >/dev/null 2>&1 || true
  rmdir "$TMP_DIR" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
git worktree add -q --detach "$WT" "$HEAD_SHA"

PROMPT="$(PR="$PR" TITLE="$TITLE" BASE="origin/$BASE" EXTRA="$EXTRA" python3 - "$HERE/review_prompt.md" <<'PY'
import os, sys
text = open(sys.argv[1], encoding="utf-8").read()
for key in ("PR", "TITLE", "BASE", "EXTRA"):
    text = text.replace("{{%s}}" % key, os.environ[key])
print(text)
PY
)"

echo "审查 PR $PR（$HEAD_SHA，基线 origin/$BASE），模型 $MODEL"
run_agy() { # $1 提示词，其余参数原样传给 agy
  local prompt="$1"; shift
  (cd "$WT" && agy -p "$prompt" "$@" --model "$MODEL" --mode plan --sandbox \
    --settings "$HERE/settings.json" --print-timeout "${AGY_TIMEOUT:-40m}" \
    --output-format json </dev/null >"$OUT.json" 2>"$OUT.err") || { cat "$OUT.err" "$OUT.json" >&2; exit 1; }
  # 磁盘满的时候 agy 写不出结果，退出码却是 0
  [ -s "$OUT.json" ] || { echo "agy 没有任何输出，先用 df -h 看磁盘是不是满了" >&2; exit 1; }
}
# 命令没放行时整轮会中止，正文为空或只有半截，状态却仍是 SUCCESS。这时输出对话编号，好接着审
denied_conversation() {
  python3 -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
if d.get("denied_actions"):
    print(d.get("conversation_id") or "")' "$OUT.json"
}

rm -f "$OUT.md"
run_agy "$PROMPT"
for try in 1 2 3; do
  CONV="$(denied_conversation)"
  [ -n "$CONV" ] || break
  echo "有命令没放行，接着审（第 $try 次）"
  run_agy "你刚才用了没放行的命令，被拒绝了。只用允许的命令，每次一条，不要用管道、&&、重定向、cd、python、sed、find，也不要给 git 加 --output；读文件用自带工具。不要写计划文档，接着刚才的进度审完，直接输出完整报告。" --conversation "$CONV"
done

if [ -n "$(git -C "$WT" status --porcelain --ignored)" ]; then
  echo "agy 改动了审查目录里的文件，这次审查作废：" >&2
  git -C "$WT" status --short --ignored >&2
  exit 1
fi

python3 - "$OUT.json" "$OUT.md" "$HEAD_SHA" "$MODEL" "$WT" <<'PY'
import json, re, sys
src, dst, sha, model, wt = sys.argv[1:]
data = json.load(open(src, encoding="utf-8"))
body = (data.get("response") or "").strip()
if data.get("status") != "SUCCESS" or not body or data.get("denied_actions"):
    sys.exit("审查没有完成：status=%s denied=%s" % (data.get("status"), data.get("denied_actions")))
# 仓库是公开的：把指向本机目录的链接改成仓库内路径
for root in (wt, wt.replace("/private/", "/", 1)):
    body = re.sub(r"\[[^\]]*\]\((?:file://)?" + re.escape(root) + r"/([^)#]*)(?:#(L[^)]*))?\)",
                  lambda m: "`" + m[1] + (":" + m[2] if m[2] else "") + "`", body)
    body = body.replace("file://" + root + "/", "").replace(root + "/", "").replace(root, ".")
if re.search(r"/Users/|/var/folders/", body):
    print("注意：报告里还有本机路径，发评论前先删掉", file=sys.stderr)
with open(dst, "w", encoding="utf-8") as f:
    f.write("**agy 审查**（模型 `%s`，提交 `%s`）\n\n%s\n" % (model, sha[:7], body))
print("用时 %.0f 秒，报告：%s" % (data.get("duration_seconds") or 0, dst))
PY
