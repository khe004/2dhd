# #69 通用件原稿

三张 JPG 由 `agy`（Gemini Neon，内置 `image-generator` 子代理）按纯文字提示词生成，没有用参考图。
`make_kit_textures.py` 把原稿处理成 128×128 无缝贴图和法线，之后重跑 `build_kit.py`，再把六张图拷到 `demos/godot-cuihu/assets/models/wd_kit_wk_*.png`。
重新导入 Godot 后检查 `.import` 里 `mipmaps/generate=false`，替换贴图时它会被改回 `true`。

- 共用：Seamless tileable game texture, square, true chunky pixel art with hard pixel edges, limited palette of about 8 muted colours, orthographic front-on, completely flat even lighting, no cast shadows, no perspective, no text, no border, uniform density with no single eye-catching feature. Original artwork.
- `wk_stone`：the surface of one old weathered blue-grey white stone slab at a misty Taoist mountain temple, fine pitting, soft water stains, thin pale green moss patches. Absolutely no brick seams, no joints, no cracks forming blocks.
- `wk_rock`：rough natural mountain cliff face, painted like axe-cut texture strokes in Chinese landscape painting: large angular chiselled facets, chipped ledges running roughly horizontal at uneven heights, crossed by some steep jagged vertical breaks. Facets separated only by tone changes, never by outlines. NO bricks, NO stacked stones, NO mortar lines, NO thin parallel stripes, not wood grain. Slight moss tint on ledges.
- `wk_grass`：top-down mossy short grass on a mountain rock top, olive green, small clumped tufts of blades, uneven dark and light patches, a few dry yellowish blades, no flowers.
