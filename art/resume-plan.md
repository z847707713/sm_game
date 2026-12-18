# 动漫风迁移 · 续跑清单

> 最后更新：2026-12-18
> 用途：额度恢复后接着生成，不用重新回忆进度和提示词。正式规范见 `art/README.md`。

## 一、当前状态

| 项 | 数量 | 状态 |
|---|---:|---|
| 角色标准像 | 10 | 已生成、已抠图；其中**赵志刚（年龄偏嫩）、陈建国（脸部偏写实）需重做** |
| 场景 S01–S08 | 8 | 已生成 |
| 场景 S09、S10 两张、S11、S12、S13 | 6 | 未生成 |
| 表情差分 | 24 | 未生成 |
| 线索 / 推论 | 35 | 本轮不换风，保持原样 |

- 沈砚标准像 = `style-explore/anime-reference/shenyan_v2.png`（已确认）
- S01 = `style-explore/anime-reference/newsroom_v3.png`（已确认）
- 已生成原图在 `art/source/characters/`、`art/source/backgrounds/`
- 已抠图透明立绘在 `art/derived/characters/`（10 张，透明通道已检查）
- **`assets/art/` 正式导出资源尚未切换**，游戏目前仍使用旧版完整资源
- 旧图与旧导出资源归档：`art/source/_archive/20261218-piying-to-anime/`

## 二、恢复前提

- 中断原因：Agent Plan 月度额度耗尽（服务端 `AccountQuotaExceeded`）
- 月度重置：**2027-01-10 23:59:59 +08:00**
- 当前 profile：`agent-plan_cn-beijing_personal`
- 当前模型：`doubao-seedream-5.0-pro`
- 恢复前先确认额度：

```powershell
arkcli usage plan --profile agent-plan_cn-beijing_personal --product agent-plan --format json
```

## 三、恢复顺序

先处理画风 / 年龄有问题的标准像，再补齐剩余项；否则表情会基于旧标准像生成。

```powershell
# 0. 看还差哪些
python tools/generate_art.py --list

# 1. 重做有问题的标准像（成功后才归档旧图）
python tools/generate_art.py --only zhaozhigang_00_neutral --force
python tools/generate_art.py --only chenjianguo_00_neutral --force

# 2. 用新标准像重做对应角色的表情
python tools/generate_art.py --config art/generation-expressions.json --only zhaozhigang_01_evasive --force
python tools/generate_art.py --config art/generation-expressions.json --only zhaozhigang_02_angry --force
python tools/generate_art.py --config art/generation-expressions.json --only zhaozhigang_03_ashamed --force
python tools/generate_art.py --config art/generation-expressions.json --only chenjianguo_01_joking --force
python tools/generate_art.py --config art/generation-expressions.json --only chenjianguo_02_stern --force
python tools/generate_art.py --config art/generation-expressions.json --only chenjianguo_03_grave --force

# 3. 补齐剩余场景（已有文件自动跳过）
python tools/generate_art.py

# 4. 补齐 24 张表情
python tools/generate_art.py --config art/generation-expressions.json

# 5. 全部标准像确认后，重新抠图
python tools/cutout_characters.py --overwrite

# 6. 刷新验收画册
python tools/build_art_preview.py

# 7. 最后才导出游戏资源
python tools/export_game_art.py
```

> `--force` 只在生成成功后才把旧图移入 `source/_archive/<id>/`；失败会保留旧图。
> 第 5 步必须在所有角色标准像定稿后跑，否则透明立绘会和原图不一致。
> 注意：当前 `tools/generate_art.py` 每项只传 **一张**参考图——表情任务传的是 `job.reference`（该角色的新标准像），不会额外再传 `style-explore/anime-reference/reference.png`；风格由标准像本身继承。若希望表情同时带风格参考图，需先改脚本支持多图输入再生成。

## 四、角色修订清单（画风与年龄）

### 已记录反馈

- 截图反馈：**35 岁的赵志刚看起来比 22 岁的沈砚年轻**。
  - 初步判断：不是画风本身错，而是年龄特征没写够；各角色分开生成，缺少同框年龄对照。
  - 待确认：是赵志刚偏嫩、沈砚偏老，还是两者都有。
- 截图反馈：**陈建国的脸偏写实，和沈砚、韩长贵不是同一画风**（半写实/厚涂感的明暗与皱纹，缺少干净的动漫线稿和赛璐璐色块）。
  - 原话补充：**"不是一个平面里的，不是一个世界的"** —— 问题不只是脸上多了皱纹，而是他的脸像从另一套写实/半写实美术里贴过来的，没有和其他角色处在同一个二维动画世界。
  - 重做时的硬标准：和沈砚、韩长贵并排放，应像同一个动画里出来的角色；线稿粗细、五官概括方式、阴影色块、眼睛画法、肤色和整体色彩必须统一，禁止单个角色半写实化。

### 赵志刚（优先：年龄偏嫩）

把 `art/generation-jobs.json` 里 `zhaozhigang_00_neutral` 的 `subject` 替换为：

```text
赵志刚，35岁男下岗工人，肩背僵硬，脸型清瘦硬朗，颧骨和下颌更明显，眼下有疲态和浅细纹，可带少量胡茬，头发凌乱；穿洗得发白的工装，拿着空白的水暖维修纸牌，神情窘迫而警觉。要有被生活磨过的粗糙感，但只是比沈砚成熟，不要画成四五十岁的老人，不要少年脸、学生气或奶油小生。
```

### 陈建国（画风偏写实）

把 `art/generation-jobs.json` 里 `chenjianguo_00_neutral` 的 `subject` 替换为：

```text
陈建国（陈叔），48岁男老记者，微胖，鬓角略白；采用干净流畅的二维动画线稿和赛璐璐块状阴影，五官比例、脸部线条、眼睛画法和整体色彩与沈砚等角色保持同一动漫画风，和所有角色像同一部二维动画里的角色、处在同一个平面和同一个世界，不要脸部单独半写实或像从另一套画风贴过来。年龄感靠鬓角白发、简洁的眼角和法令纹线条、沉稳体态与神态体现，不要厚涂，不要写实皮肤质感、写实皱纹堆叠、照片感脸部明暗或褐色做旧滤镜。穿旧深色夹克和毛衣，一手端掉漆搪瓷保温杯，另一手夹烟，眼神老练，带调侃和威严。
```

> 改完后陈建国的 3 张表情（`chenjianguo_01_joking`、`_02_stern`、`_03_grave`）要用新标准像重做。

### 沈砚（按需）

```text
沈砚，22岁男实习记者，身形清瘦单薄，脸部线条柔和，眼神清亮，带刚毕业的青涩和新人拘谨；短发，穿略显宽大的深灰夹克、旧衬衫和长裤，挎帆布采访包，手拿小采访本和笔。不要蓄胡、不要深法令纹、不要沧桑感。
```

> 沈砚第二版是你已确认的样图。改提示词会重做标准像，进而影响他的 3 张表情，**非必要不改**。

### 其他角色

若韩长贵、刘保安、王秀兰、马主任、老李也普遍显小，再统一补年龄锚点（细纹、皮肤粗糙度、体态、白发比例），不要只调赵志刚一个人。

## 五、未完成清单

场景：`S09_committee`、`S10_power_room`、`S10_rooftop`、`S11_restaurant`、`S12_layout`、`S13_alley`

表情：`shenyan_*` 3、`chenjianguo_*` 3、`hanchanggui_*` 2、`liubaoan_*` 2、`wangxiulan_*` 2、`zhaozhigang_*` 3、`zhangjie_*` 2、`laoli_*` 2、`mazhuren_*` 2、`qianjin_*` 3，共 24 张。

## 六、验收注意

- 生成成功只代表文件可用；人物年龄、结构、服装一致性和场景细节要逐张看。
- 重点检查：赵志刚与沈砚的年龄差、钱进/马主任的中年感、韩长贵的老年感。
- **画风世界统一**：所有角色并排看必须像同一部二维动画里的角色，不能有谁的脸单独偏写实、偏厚涂或像从另一个世界贴进去。
- 场景检查：是否仍有写实材质、可读文字、现代物品。
- 正式导出前不要运行 `export_game_art.py`，否则会把半成品写进 `assets/art/`。
