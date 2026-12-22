#!/usr/bin/env python3
"""任务 #70 武当弟子练剑精灵：256x384，每格 64x96，四列是一套循环剑法。流程同 #59。"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "59_qingxu_combat"))
import make_qingxu as mq

if __name__ == "__main__":
    s, m = mq.sheet(mq.frames(HERE / "raw/npc_wudang_drill_raw.jpg", 3.25), 64)
    (s,), _ = mq.quantize([s])
    mq.export("npc_wudang_drill", s, 64, m)
