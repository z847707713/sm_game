# 《署名》美术资源

> 当前方向（2026-12-18 起）：**角色与场景采用二维动漫风**。角色以沈砚第二版为基准，场景以 S01 第三版为基准；风格参考和各轮样图见 `style-explore/anime-reference/`。
>
> **线索、道具与推论卡也已改用二维动漫画风**（2026-12-21 修正）：与角色/场景同一套手绘赛璐璐风格——干净深色轮廓线、平整色块、少量明确阴影，深灰蓝纯色背景 + 极细暗红边框；不再使用皮影/剪纸风。旧皮影风角色和场景原图、透明立绘及导出资源已归档到 `source/_archive/20261218-piying-to-anime/`。
>
> **机制变更（2026-12-30）**：`docs/01-序章-豆腐块.md` v2.7 已移除推理板 / 推论判断机制，`source/deductions/` 与 `assets/art/deductions/` 的 9 张推论卡不再被流程引用，仅作素材保留。
>
> **迁移进度（2026-12-22 更新）**：10 张角色标准像（含 24 张表情差分，`source/characters/` 共 34 张）、14 张场景（S01–S13，其中 S10 两张）与 35 张线索/推论卡已全部有图，验收画册 **ready 83 / 83**。陈建国、赵志刚标准像已用 Bing Image Creator 图生图重做为统一二维动画风（赵志刚补全左手）；24 张表情差分全部用 Bing 图生图完成；场景 S09_committee、S10_power_room、S10_rooftop、S11_restaurant、S12_layout、S13_alley 均改用 Bing 重出（1248×832 裁 16:9 放大到 2048×1152；旧 ChatGPT / Gemini / 魔搭版本已归档到 `free-image-out/scenes/_rejected/`），S01–S08 保留 Seedream 2560×1440。**35 张线索/推论卡**已用具体分镜式情景画面重做并入库（`source/clues/` 26 张、`source/deductions/` 9 张，1024×1024 PNG）。上述 Bing 批次模型为 `MAI-Image-2.6-Flash`，经 Bing Image Creator + OpenCode 应用内浏览器登录态生成，逐张做过无水印检测与五指/文字验收。**`assets/art/` 已切换为这批新图（2026-12-22 由 `export_game_art.py` 全量导出，`catalog.json` 含 34 角色 / 14 场景 / 26 线索 / 9 推论），游戏 UI 也已统一为同套深灰蓝 + 暗红细框配色。后续新增美术仍按「先入库 → 去背 → 导出」流程执行，归档说明见 `resume-plan.md`。**
>
> 本目录保存 AI 生成原图、筛选记录和后续处理后的游戏资源。角色与场景均以 2003 年前后的中国北方工业小城为背景；画面中不生成需要准确阅读的文字，报纸、证件、招牌上的文字由 Godot 后期叠加。

## 目录

```text
art/
├─ style-explore/       # 旧皮影样张与本轮动漫风参考、各轮对比页
├─ source/              # 模型生成的原始图，不直接视为最终游戏资源
│  ├─ characters/       # 角色标准像与表情差分
│  ├─ backgrounds/      # 场景背景
│  ├─ clues/            # 26 张线索与道具图
│  └─ deductions/       # 9 张推论卡（已停用，仅保留）
├─ derived/             # 派生资源（由脚本生成，不手改）
│  └─ characters/       # 去背后的透明 PNG，导出脚本优先取这里
└─ ../assets/art/       # 压缩后的 JPG / 角色 PNG 与 catalog.json，Godot 实际加载
```

> 角色原图带纯色或轻微渐变背景，导出前必须 `python tools/cutout_characters.py --overwrite` 重新去背，否则可能露出旧背景或继续使用归档前的透明立绘。场景与线索图不需要去背。

## 统一视觉规范

### 角色与场景

- **造型**：二维动画人物，干净流畅的线稿、通透的动漫眼睛、成组概括的头发和赛璐璐块状阴影；轮廓必须能区分年龄、体型、职业与性格。所有角色必须像同一部二维动画里的角色、处在同一平面和同一个世界，禁止单个角色半写实化、厚涂化或像从另一套画风贴过来。
- **色彩**：贴近 `style-explore/anime-reference/reference.png` 的整体色彩关系；角色服装以灰蓝、旧褐、墨色等朴素年代色为主，场景可用暖黄灯光与冷蓝暮色对比。
- **质感**：平整色块、少量柔和高光；减少皮肤、布料、墙面和金属的写实纹理。不要厚涂、照片级材质、三维渲染感、密集噪点或大面积褐色做旧滤镜。
- **年代**：旧夹克、工装、中山装、的确良衬衫、帆布包、搪瓷杯、CRT 电视、自行车、BP 机。
- **避免**：写实照片脸、皮影镂空、剪纸刀刻、仙侠/古装、现代潮流服饰、现代智能手机、现代液晶显示器、炫光特效、恐怖血腥。
- **文字**：生成图中出现的乱码文字不作为信息；关键日期、姓名、线索内容一律在 UI 中排版。

### 线索、道具与推论卡

- 与角色/场景统一为二维动漫画风（手绘赛璐璐、干净深色轮廓线、平整色块、少量明确阴影），深灰蓝纯色背景 + 极细暗红边框，卡片感与档案、报纸 UI 保持一致。
- 道具轮廓清晰、居中，具体文字由 UI 呈现；画面内不生成可读文字、数字或乱码。

## 角色识别设计

| 角色 | 年龄 | 轮廓与服装 | 随身识别物 | 表情计划 |
|---|---:|---|---|---|
| 沈砚 | 22 | 清瘦、短发、宽大深灰夹克 | 帆布采访包、小采访本 | 中性、认真、惊讶、愧疚 |
| 陈建国 | 48 | 微胖、旧夹克、鬓角略白 | 搪瓷保温杯、香烟 | 中性、调侃、严肃、沉重点 |
| 韩长贵 | 58 | 瘦削、驼背、洗旧工装 | 修车工具、旧厂徽 | 中性、愁苦（回忆/遗像用） |
| 刘保安 | 55 | 中等身材、旧保安棉大衣 | 手电筒、登记本 | 中性、赔笑、紧张 |
| 王秀兰 | 50 | 微胖、卷发、围裙套袖 | 菜篮/择菜盆 | 中性、热心、悲伤 |
| 赵志刚 | 35 | 肩背僵硬、洗白工装 | 水暖维修纸牌 | 中性、躲闪、恼怒、窘迫 |
| 张姐 | 40 左右 | 利落、烫发、花布围裙 | 瓜子/柜台 | 中性、健谈、神秘 |
| 老李 | 60 左右 | 精瘦、老花镜、油污围裙 | 补胎工具 | 中性、叹气、压低声音 |
| 马主任 | 50 左右 | 端正、深色外套、老花镜 | 档案夹 | 中性、官腔、为难 |
| 钱进 | 52 | 矮胖、皮包、夹克/衬衫 | 黑色皮包、香烟 | 中性、假笑、慌乱、颓然 |

## 场景清单

| 文件前缀 | 场景 | 时间/气氛 |
|---|---|---|
| `S01_newsroom` | 报社编辑部 | 傍晚，日光灯、传真机、旧办公桌 |
| `S02_gate` | 小区大门与门卫室 | 夜，铁门、登记窗口、昏黄门灯 |
| `S03_courtyard` | 楼下现场 | 夜，粉笔人形、警戒线、垃圾桶、墙根 |
| `S04_stairwell` | 五号楼楼道 | 夜，斑驳墙面、电表箱、楼梯扶手 |
| `S05_wang_home` | 王秀兰家 | 夜，暖色白炽灯、旧沙发、餐桌与菜盆 |
| `S06_zhao_door` | 赵志刚家门口 | 夜，对门铁门、门帘、昏暗楼道 |
| `S07_shop` | 小卖部 | 夜，货架、玻璃柜台、公用电话 |
| `S08_bike_shed` | 车棚与修车摊 | 傍晚/夜，自行车、工具、旧雨棚 |
| `S09_committee` | 居委会 | 日/夜，档案柜、办公桌、拆迁通知栏 |
| `S10_power_room` | 配电房 | 夜，铁门、配电箱、停电通知 |
| `S10_rooftop` | 楼顶 | 夜，城市旧楼轮廓、五楼窗户外视线 |
| `S11_restaurant` | 街边小饭馆 | 夜，油腻木桌、花生米、啤酒、后厨暖光 |
| `S12_layout` | 报社拼版桌 | 深夜，版面样纸、铅字、红笔、台灯 |
| `S13_alley` | 报社巷口 | 三周后白天/黄昏，墙根、冷风、纸牌 |

## 批量生成与验收

任务清单分为三份：

- `generation-jobs.json`：10 张角色标准像 + 14 张场景；当前动漫风批次沿用已确认的沈砚与 S01，其余重新生成
- `generation-expressions.json`：24 张表情差分，每张引用对应角色的新动漫风标准像
- `generation-clues.json`：26 张线索道具 + 9 张推论卡（配置共 35 项）；2026-12-21 起改为二维动漫画风（赛璐璐道具卡/推论卡，深灰蓝背景 + 暗红细框），线索 ID 已与序章文档核对一致

生成脚本使用本机 `arkcli` 的 Agent Plan 图像资源，**不会自动重试失败请求**；已有原图会跳过，因此中断后可安全重跑。所有任务共用 `generation-manifest.json`，按唯一 ID 记录状态。2026-12-22 实际完成的 Bing 批次（角色重做、24 张表情、6 张场景、35 张线索/推论）由 `free-image-out/` 原图与 `art/logs/register-*.py` 入库，三份配置里的 Seedream 提示词仍保留作后续参考。

```powershell
pip install -r tools/requirements.txt
python tools/generate_art.py          # 标准像与场景；串行生成，失败即停
python tools/generate_art.py --config art/generation-expressions.json
python tools/generate_art.py --config art/generation-clues.json
python tools/generate_art.py --list   # 查看当前清单的待生成项
python tools/generate_art.py --only qianjin_00_neutral --force
                                      # 只重生成一项；旧图归档到 source/_archive/
python tools/cutout_characters.py --overwrite
                                      # 换风或重生成标准像后，必须刷新全部透明立绘
python tools/build_art_preview.py     # 汇总三份清单，刷新 gallery.html 与 asset-index.json
python tools/export_game_art.py       # 优先使用 derived 透明立绘，压缩背景并刷新 catalog.json
```

**Bing Image Creator 通道：free-image-gen 技能（2026-12-22 当前主力）**

2026-12-22 完成的 35 张线索/推论卡、24 张表情差分、陈建国/赵志刚标准像重做，以及 S09_committee、S10_power_room、S10_rooftop、S11_restaurant、S12_layout、S13_alley 共 6 张场景，均经 `free-image-gen` 技能的 Bing Image Creator 渠道生成：由 OpenCode 应用内浏览器（`tools.browser.*`，标签页在对话旁可见）操作，需先由用户本人在该浏览器登录微软账号并关闭「在我创建的图像上显示水印」。角色/表情用「上传图像」传同角色参考图做图生图，人物用 2:3 图生图后居中裁 9:16 放大到 1440×2560（`art/logs/register-characters.py`、`art/logs/register-expressions.py`）；场景用 3:2 文生图后裁 16:9 放大到 2048×1152（`art/logs/register-scenes.py`）。保存前用 `opencode_browser_save.py` 下载并检测右上角 `Made with AI` 水印，无水印才入库。完整流程见技能 `references/opencode-browser.md`。

**备选通道：MCode 自带图像模型**

火山 Agent Plan 月度额度耗尽时走这条，完整提示词与参数存放在 `generation-mcode.json`：

```powershell
# 1. 参考图先上传成临时 URL，提示词里按顺序用 图1 / 图2 指代
mcode-tools upload_temp_url "art/style-explore/anime-reference/reference.png"
mcode-tools upload_temp_url "art/style-explore/anime-reference/shenyan_v2.png"
# 2. 拼好 requests 数组后调用（参考图填进 reference_images[].url）
mcode-tools connector call connector__matrix__generate_image --args-file art/logs/mcode-args.json
# 3. 取回产物
mcode-tools get_asset_url <node_id>
```

出图消耗充值积分，余额不足时返回 `402`（需至少 100 积分可用额度）；签到免费积分不能用于图像生成，所以单批张数有限。生成的原图先放 `style-explore/mcode-<日期>/`，核验通过再装入 `source/characters/`。

每次生成的文件尺寸、大小、状态和用量遥测记录在 `generation-manifest.json`；失败时的 stdout/stderr 保存在 `art/logs/`。`source/` 是原图，`preview/` 只是压缩验收缩略图，Godot 只引用 `assets/art/` 中由 `export_game_art.py` 导出的资源，不直接加载 `source/` 或 `preview/`。

## 生成与验收约定

1. 每个角色先生成 `*_00_neutral` 标准像，再以标准像为人物参考生成表情差分。
2. 表情差分保留同一服装、体型、发型与构图，只改变眉眼、嘴部和姿态。
3. 场景图先作为完整背景使用；可交互热点随后在 Godot 中叠加，不要求模型准确画出所有道具。
4. 线索/推论卡用具体、一眼能懂的分镜式画面（道具特写或情景剪影），深灰蓝纯色底 + 极细暗红圆角边框；画面内不出现可读文字、数字、乱码或水印，具体文字由 UI 显示。
5. 生成图可能出现多余手指、乱码、重复物件或结构错误。筛选后记录到 manifest；明显不合格的图不进入 `game/`。
6. `source/` 原图体积较大，是否纳入 Git 由 `.gitignore` 控制；需要保留可重新生成的提示词与文件映射。
