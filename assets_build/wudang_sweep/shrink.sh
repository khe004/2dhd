#!/bin/sh
# 把挑中的原稿缩到游戏像素：sh shrink.sh <painted_motion.py> <make_plans.py 用过的工作目录> <人> <侧面序号> <正面序号> <背面序号>
here=$(cd "$(dirname "$0")" && pwd); tool=$1; work=$2; who=$3; shift 3
for view in side front back; do
  n=$who-$view; rm -rf "$work/$n" "$work/$n-a"; mkdir -p "$work/$n"
  cp "$work/plan_${who}_$view.json" "$work/$n/plan.json"; cp "$work/${who}_$view.png" "$work/$n/"
  (cd "$work/$n" && python3 "$tool" read --plan plan.json --ask "$work/ask-$n" --painting "$here/raw/agy_${who}_${view}_$1.jpg" --output-dir k && python3 "$tool" ask --plan plan.json --sheet a --output-dir a) || exit 1
  cp "$work/$n/a/1-rough.png" "$here/raw/${who}_${view}_rough.png"; shift
done
