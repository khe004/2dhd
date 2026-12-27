#!/bin/bash
# 粗模出图：./run.sh <输出目录>
set -e; H=$(cd "$(dirname "$0")" && pwd); O=$1; mkdir -p "$O/empty"; touch "$O/empty/project.godot"
cd "$H"; python3 layout_village.py "$O/village.json"
"${GODOT:-godot}" --path "$O/empty" -s "$H/graybox_village.gd" --windowed --resolution 1280x720 -- "$O/village.json" "$H/../../demos/godot-cuihu" "$O" 2>&1 | grep -vE "^$|Godot Engine|Metal|Vulkan" | sort | uniq -c | head -20
