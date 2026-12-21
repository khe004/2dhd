# 11_audio_synth：原创国风物理建模音频合成管线

100% 本项目 Python 程序化合成（**CC0-1.0** 等价授权，零外部受版权保护素材），用于生成《江湖武侠 HD-2D》(`demos/godot-cuihu/assets/audio/`) 的全部配乐、环境声景与战斗/交互音效。

## 依赖
- Python 3
- `numpy`、`scipy`、`soundfile`（内置 libsndfile/libvorbis 支持 OGG Vorbis 编码）

## 一键复现生成
```bash
python3 assets_build/11_audio_synth/generate_audio.py
```

输出：
- `demos/godot-cuihu/assets/audio/bgm/*.ogg`（3 首无缝循环五声配乐）
- `demos/godot-cuihu/assets/audio/ambient/*.ogg`（7 层无缝循环自然声景）
- `demos/godot-cuihu/assets/audio/sfx/*.wav`（11 个低延迟 16-bit PCM 音效）
- `demos/godot-cuihu/assets/audio/audio_manifest.json`（元数据、时长、音量电平、循环衔接指标与授权声明）
