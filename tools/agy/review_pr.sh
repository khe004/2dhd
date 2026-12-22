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
git fetch -q origin "refs/heads/$BASE:refs/remotes/origin/$BASE" "refs/pull/$PR/head"

# 独立目录，检出 PR 的 head，不碰别人的工作目录
WT="$(mktemp -d "${TMPDIR:-/tmp}/agy-pr$PR.XXXXXX")/repo"
git worktree add -q --detach "$WT" "$HEAD_SHA"
trap 'git -C "$ROOT" worktree remove --force "$WT"' EXIT

PROMPT="$(PR="$PR" TITLE="$TITLE" BASE="origin/$BASE" EXTRA="$EXTRA" python3 - "$HERE/review_prompt.md" <<'PY'
import os, sys
text = open(sys.argv[1], encoding="utf-8").read()
for key in ("PR", "TITLE", "BASE", "EXTRA"):
    text = text.replace("{{%s}}" % key, os.environ[key])
print(text)
PY
)"

echo "审查 PR $PR（$HEAD_SHA，基线 origin/$BASE），模型 $MODEL"
(cd "$WT" && agy -p "$PROMPT" --model "$MODEL" --mode plan --sandbox \
  --settings "$HERE/settings.json" --print-timeout "${AGY_TIMEOUT:-40m}" \
  --output-format json </dev/null >"$OUT.json" 2>"$OUT.err") || { cat "$OUT.err" >&2; exit 1; }

if [ -n "$(git -C "$WT" status --porcelain)" ]; then
  echo "agy 改动了审查目录里的文件，这次审查作废：" >&2
  git -C "$WT" status --short >&2
  exit 1
fi

# 权限被拒时 agy 仍然返回 SUCCESS，只是正文为空，所以要自己判断
python3 - "$OUT.json" "$OUT.md" "$HEAD_SHA" "$MODEL" "$WT" <<'PY'
import json, os, re, sys
src, dst, sha, model, wt = sys.argv[1:]
data = json.load(open(src, encoding="utf-8"))
body = (data.get("response") or "").strip()
if data.get("status") != "SUCCESS" or not body:
    sys.exit("审查没有产出：status=%s denied=%s" % (data.get("status"), data.get("denied_actions")))
# 仓库是公开的：把指向本机目录的链接改成仓库内路径
for root in {wt, os.path.realpath(wt)}:
    body = re.sub(r"\[[^\]]*\]\((?:file://)?" + re.escape(root) + r"/([^)#]*)(?:#(L[^)]*))?\)",
                  lambda m: "`" + m[1] + (":" + m[2] if m[2] else "") + "`", body)
    body = body.replace("file://" + root + "/", "").replace(root + "/", "")
with open(dst, "w", encoding="utf-8") as f:
    f.write("**agy 审查**（模型 `%s`，提交 `%s`）\n\n%s\n" % (model, sha[:7], body))
print("用时 %.0f 秒，报告：%s" % (data.get("duration_seconds", 0), dst))
PY
