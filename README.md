# 《署名》 / Byline

一个初出茅庐的调查记者，在千禧年前后的城市里，用一篇篇报道揭开一个个案子，也一点点靠近一桩被埋掉的旧事。

- 类型：2D 叙事推理（剧情驱动 / 单元剧 / 本格指认）
- 引擎：Godot 4（GDScript）
- 体量：五章短篇集，单章约 1～1.5 小时
- 当前阶段：序章可玩 Demo（调查、推理、对质、拼版与双结局已接入）

## 运行 Demo

双击 **`run.bat`** 即可启动（首次运行会自动导入工程）。也可以使用 PowerShell 入口：

```powershell
.\run.ps1                 # 启动游戏
.\run.ps1 -Mode editor    # 打开 Godot 编辑器
.\run.ps1 -Mode test      # 校验剧情数据 + 运行 94 项集成测试
.\run.ps1 -Mode data      # 仅校验剧情数据
.\run.ps1 -Mode shots     # 重新生成 art/screenshots/ 关键界面截图
```

脚本优先使用 `.tools\godot\` 里的 Godot 4.8；也可通过 `GODOT_BIN` 环境变量或 PATH 中的 `godot` 指定。

不用脚本时，用 Godot 4.8 stable 导入 `project.godot` 按 F5，或运行：

```powershell
godot --path .
```

操作：

- 鼠标点击场景编号或右侧清单调查；对话中点击 / `Enter` / `Space` 继续。
- 对话框右上角「自动 ▶」可切换自动播放，适合想连续看剧情的段落。
- `N` 打开采访本，`R` 打开推理板，`M` 返回地图，`Esc` 关闭面板。
- 推理板不需要手动拼：两条相关线索到手，推论会自动成立；进去看已成立的推论和还缺哪条即可。
- 对质第二回合先完成两次追问；信心归零不会 Game Over，陈叔会救场。
- 拼版支持点击放置和拖放；标题与赵志刚卡片的位置决定 A / B 分支。
- 编辑器运行时，自动存档位于 `builds/saves/`；导出后位于可执行文件旁的 `saves/`。标题页可“继续采访”。
- 当前已有 33 张基础美术；缺失的表情、线索图和推论卡会回退到角色标准像或纸质占位卡，不影响流程。

验证剧情数据与完整流程：

```powershell
python tools/validate_chapter.py
godot --headless --path . --script res://tests/test_runner.gd
```

重新导出新增美术：

```powershell
python tools/cutout_characters.py   # 角色去背，输出透明 PNG 到 art/derived/
python tools/export_game_art.py     # 压缩并刷新 assets/art/catalog.json
```

角色立绘必须先去背再导出：游戏把人物当"站在场景里的真人"画，底部被对话框裁切。未去背的原图会带一块深棕纸纹板，一眼看出是贴上去的。已去背的图缓存在 `art/derived/characters/`，加 `--overwrite` 才会重切。

## 文档

| 文件 | 说明 |
|---|---|
| `docs/00-项目基调.md` | 上位设定：主题、五章结构、五拍玩法、设计原则、禁区 |
| `docs/01-序章-豆腐块.md` | 序章《豆腐块》完整设计 + 全部剧本 |
| `docs/02-对话演出规范.md` | 对话分层、分块、节奏、立绘站位、微动与自动播放规则 |
| `art/README.md` | 已选定的皮影/剪纸画风、角色与场景清单、资源规范 |
| `art/gallery.html` | 本地美术验收画册（运行 `python tools/build_art_preview.py` 刷新） |
| `AGENTS.md` | 协作约定：文档规范、设计红线、修改时必须同步的位置 |

## 玩法一句话

**接题 → 调查 → 阻碍 → 对质 → 发稿（拼版面）**，序章一次教完全部，之后每章循环不变。
