# 动漫风迁移 · 续跑清单

> 最后更新：2026-12-22（**全部 83 项已就绪，ready 83 / 83**）
> 用途：记录本轮迁移的完成状态、归档位置和若需重做时的操作入口。正式规范见 `art/README.md`。

## 一、当前状态

| 项 | 数量 | 状态 |
|---|---:|---|
| 角色标准像 | 10 | 已全部有图并入库（1440×2560）。8 张为 Seedream 动漫基准（沈砚 = `shenyan_v2.png`）；陈建国、赵志刚于 2026-12-22 用 Bing Image Creator 图生图重做，统一二维动画风，赵志刚补全左手 |
| 表情差分 | 24 | **2026-12-22 全部完成并入库**（1440×2560）。Bing Image Creator 图生图（上传对应角色标准像，2:3）→ 居中裁 9:16 → 放大；逐张验收无水印、无错手/换装 |
| 场景 S01–S08 | 8 | 已生成并入库（Seedream，2560×1440） |
| 场景 S09、S10_power_room、S10_rooftop、S11、S12、S13 | 6 | **2026-12-22 全部改用 Bing 重出并入库**（1248×832 裁 16:9 → 2048×1152，无水印、无可读文字）。旧 S09（ChatGPT）、S10_rooftop（Gemini）、S10_power_room / S11 / S12 / S13（魔搭兜底）已归档到 `free-image-out/scenes/_rejected/` |
| 线索 / 道具 / 推论卡 | 35 | **2026-12-22 完成并入库**：26 线索 `source/clues/` + 9 推论 `source/deductions/`，1024×1024 PNG，Bing Image Creator（`MAI-Image-2.6-Flash`）+ OpenCode 应用内浏览器，无水印检测通过 |
| 透明立绘（derived） | 34 | `art/derived/characters/` 已在全部标准像/表情定稿后重新抠图（`python tools/cutout_characters.py --overwrite`） |
| 验收画册 | 83 | `art/asset-index.json` 与 `art/gallery.html` 已刷新为 **ready 83 / missing 0** |

- 已生成原图在 `art/source/characters/`（34 张：10 标准像 + 24 表情）、`art/source/backgrounds/`（14 张）、`art/source/clues/`、`art/source/deductions/`。
- 已抠图透明立绘在 `art/derived/characters/`（34 张）。
- **`assets/art/` 已切换为全部新图**（2026-12-22 运行 `python tools/export_game_art.py` 导出 34 角色 PNG / 14 场景 JPG / 26 线索 JPG / 9 推论 JPG，共 83 张，并清理了旧角色 `.jpg.import` 残留）。
- 游戏 UI 已同步统一为动漫风：`scripts/ui_kit.gd` 与各 screen 由旧棕纸/金字/楷体改为深灰蓝面板、暖米白文字、暗红细边框与无衬线标题；采访本/推理板与对质材料弹窗的线索/推论图已加统一的暗底细框卡片，材料弹窗补上缩略图。
- 旧图与旧导出资源归档：`art/source/_archive/20261218-piying-to-anime/`；陈建国旧标准像归档在 `art/source/_archive/chenjianguo_00_neutral/`。
- Bing 原图与废弃候选：`free-image-out/expressions/raw/`、`free-image-out/expressions/_rejected/`、`free-image-out/characters/raw/`、`free-image-out/characters/_rejected/`、`free-image-out/scenes/raw/`、`free-image-out/scenes/_rejected/`、`free-image-out/clues/`。

### 本轮各批次（2026-12-22）

- **35 张线索/推论卡**：Bing Image Creator 文生图 1:1（1024×1024），提示词改为「一眼看懂的具体分镜式情景画面 + 五指约束」；逐张验收后重做 7 张，废弃图在 `free-image-out/clues/_rejected/`，manifest 记录 `provider=bing-image-creator`。
- **24 张表情差分**：Bing Image Creator 图生图，上传对应角色标准像（2:3，832×1248）→ `art/logs/register-expressions.py` 居中裁 9:16 放大到 1440×2560 并更新 manifest。
- **赵志刚标准像**：Bing Image Creator 图生图（2:3），修掉左手缺失；旧图在 `free-image-out/expressions/_rejected/zhaozhigang_00_neutral_missing_left_hand.png`。
- **陈建国标准像**：Bing Image Creator 图生图（上传其表情差分作为同角色动画造型参考，2:3）重绘中性表情，改掉旧 MCode 版的半写实脸；`art/logs/register-characters.py` 居中裁 9:16 放大到 1440×2560，旧 MCode 图备份在 `art/source/_archive/chenjianguo_00_neutral/`。
- **6 张场景**：Bing Image Creator 文生图 3:2（1248×832），提示词强化「所有纸张/公告栏/招牌一律空白或抽象色块，不出现任何文字」；`art/logs/register-scenes.py` 按每张内容选 `TOP_OFFSET` 裁 16:9 放大到 2048×1152，旧图在备份后归档到 `free-image-out/scenes/_rejected/`。

## 二、免费生图通道

- **2026-12-22 当前主力**：微软 Bing Image Creator + OpenCode 应用内浏览器（`tools.browser.*`），模型 `MAI-Image-2.6-Flash`，经 `free-image-gen` 技能走通；登录微软账号并关闭水印开关后无水印，支持 1:1 / 3:2 / 2:3 与上传参考图图生图。完整操作见 `~/.config/opencode/skills/free-image-gen/references/opencode-browser.md`。
- ChatGPT 网页版（`web:chatgpt`）当日冷却至 16:31；Gemini 网页版（`web:gemini`）应用内登录态缺失且免费额度极低；魔搭 Z-Image-Turbo 作兜底（画质与画风一致性较弱）；MCode 自带图像模型消耗充值积分。冷却状态可用 `python "<技能目录>\scripts\free_image.py" --status` 查看。
- 本次 Bing 批次不走 `free_image.py` CLI；原图下载、水印检测与保存用 `opencode_browser_save.py`（可 `--serve --port 8788` 批量 `POST /save`），入库用 `art/logs/register-*.py`。

## 三、若需单张重做

1. 按 `free-image-gen` 技能的 OpenCode 应用内浏览器流程在 `https://www.bing.com/images/create/ai-image-generator` 生成：
   - 线索/推论卡：1:1 文生图 → 覆盖 `art/source/<clues|deductions>/<id>.png`；
   - 场景：3:2 文生图 → 原图放 `free-image-out/scenes/raw/<id>.png` → 调 `register-scenes.py` 的 `TOP_OFFSET` 后运行；
   - 角色/表情：2:3 图生图（上传同角色标准像）→ 原图放 `free-image-out/characters/raw/` 或 `free-image-out/expressions/raw/` → 运行 `register-characters.py` / `register-expressions.py`。
2. 每张都必须通过 `opencode_browser_save.py` 的水印检测（`watermark=false`），逐张检查手指数、文字、服装一致性。
3. 改过角色标准像或表情后，重新跑：
   ```powershell
   python tools/cutout_characters.py --overwrite
   python tools/build_art_preview.py
   ```
4. 全部定稿后才导出游戏资源：
   ```powershell
   python tools/export_game_art.py
   ```

## 四、验收注意

- 生成成功只代表文件可用；人物年龄、结构、服装一致性和场景细节要逐张看。
- 重点检查：陈建国/赵志刚与沈砚并排是否像同一部二维动画的角色；24 张表情与对应标准像的发型、服装、道具一致。
- 场景检查：无写实材质、无可读/伪文字、无现代物品、无水印。
- 线索与推论卡：二维动漫画风统一；不得出现可读文字、数字或乱码文字。
- 单张重做验证通过后，随时可重跑 `export_game_art.py` 刷新 `assets/art/`（脚本会自动清掉被替换格式的旧 `.import`）。
