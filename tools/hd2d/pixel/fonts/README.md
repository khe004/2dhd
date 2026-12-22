# 匾额字体

| 文件 | 字体 | 来源 | 授权 |
| :- | :- | :- | :- |
| `MaShanZheng-Regular.ttf.gz` | 马善政毛笔楷书（Ma Shan Zheng） | <https://github.com/google/fonts/tree/main/ofl/mashanzheng>，2026-12-21 下载 | SIL OFL 1.1，全文见 `MaShanZheng-OFL.txt` |

字体内容未改动，只用 gzip 压缩（原文件 5.9 MB，超过仓库单文件 5 MB 的上限），`plaque_tool.py` 读取时在内存里解压。
原始 TTF 的 SHA-256：`6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb`。
少数生僻字没有收录（例如“髎”），工具遇到缺字会直接报错。
