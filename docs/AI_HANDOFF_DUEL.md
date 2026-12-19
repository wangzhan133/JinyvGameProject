# 鲸域 · 精灵回合对战 AI 交接

**推荐把这份文档和完整源码包一起交给下一位 AI。** 2026-12-19 核对时，GitHub 与本地各有一份独立进度。只克隆远端会缺少精灵对战，只用本地游戏版会缺少协作者的新光影。

| 收到的文件 | 接手方式 |
| --- | --- |
| `鲸域-对战与光影-完整源码-b694fe2-4f2391b.zip` | 可离线使用，内含试合并后的工程和本文。在 Godot 中导入 `whale_realm/project.godot` |
| `鲸域-精灵对战-AI增量交接-b694fe2.zip` | 适合已能访问仓库的开发者，内含本文、玩法说明、快照和 `whale-duel.bundle`。按第一节导入提交 |
| 单独的 Markdown 文件 | 可直接转发和阅读，代码需要从上述任一来源取得 |

| 版本 | 内容 |
| --- | --- |
| `ca471ae` | 共同基线，含皇城、望潮桥、精灵花园、三种武器、长枪加长和八向旅人 |
| `b694fe2` | 本地 `develop` 的回合对战游戏代码。后续的交接文档提交不改变玩法 |
| [`4f2391b`](https://github.com/wangzhan133/JinyvGameProject/commit/4f2391b9158852d7f73f473624ab6c641876f8f1) | 核对时远端 `develop` 的光影、水面倒影、战斗补光与转镜性能优化 |
| `4bf440e` | 核对时远端 `main` 已合入上述光影更新。此交接没有修改远端 |

## 给下一位 AI 的开场指令

> 请接手《鲸域》已有的精灵回合对战。如有 Git 历史，先核对分支与工作树。使用源码包时，检查 `tools/duel/battle.gd` 和 `tools/pixel/lamps.gd` 是否齐全，再运行对战测试并试玩。保留原有野外即时战斗、五波演武场、精灵花园、玩家存档和协作者的画质工作。按照用户最新要求继续，不将待讨论方向当作已确定的需求。未获新授权时工作留在本地，不推送、不改 main。

## 一、如何拿到代码

仓库为 [wangzhan133/JinyvGameProject](https://github.com/wangzhan133/JinyvGameProject)。引擎为 **Godot 4.7.2 标准版**，GDScript，GL Compatibility。游戏提交全号为 `b694fe2fd8501530296ef408b3daa8d030134d8d`。文中路径均相对工程根目录。

**拿到完整源码包**　解压后打开 `whale_realm/project.godot`，直接从第二节开始。源码包是对战版与 `4f2391b` 光影版的本地试合并快照，仅含工程文件，没有 `.git` 历史。若需要保留提交历史，请使用下方的 Git 增量包路线。

**原开发机**　先运行 `git worktree list`，进入标记为 `[develop]` 的目录，再执行下列检查。最后一条命令的退出码为 0 表示当前分支已包含回合对战。若找不到该提交，按下方增量包路线恢复。另查 `git log --left-right --oneline HEAD...origin/develop`，远端跟踪信息可能过期，比较前可用 `git fetch origin` 刷新。

```sh
git status -sb
git log -4 --oneline
git merge-base --is-ancestor b694fe2fd8501530296ef408b3daa8d030134d8d HEAD
```

**使用 Git 增量包**　解压 AI 增量交接包，在含 `whale-duel.bundle` 的目录运行下列命令。这个 Git 增量包需要共同基线 `ca471aed68f3f8bf2e07fd75d67e0d8a38d2d3d2`。使用完整克隆，保留历史。在新分支试合并，避免覆盖已有工作树。

```sh
git clone --branch develop --single-branch https://github.com/wangzhan133/JinyvGameProject.git whale_realm
cd whale_realm
git bundle verify ../whale-duel.bundle
git fetch ../whale-duel.bundle refs/heads/develop
git branch codex/duel-source FETCH_HEAD
git switch -c codex/duel-integration --no-track origin/develop
git merge --no-ff --no-commit codex/duel-source
git status -sb
git ls-files -u
```

- `codex/duel-source` 保留本地对战版和文档，`codex/duel-integration` 用于与远端协作版本一起测试。若只运行对战原版，在创建 `codex/duel-source` 后直接执行 `git switch codex/duel-source` 即可。即使使用 `--no-commit`，Git 也可能要求先配置本机的提交身份。
- 试合并成功时 Git 会停在提交之前，`git ls-files -u` 应无输出。此时对战内容在暂存区，提交后才能用 `git merge-base --is-ancestor` 检查合并结果。远端若已前进，先核对双方变更和冲突，避免硬重置或整文件覆盖。
- 若只拿到本文件且仓库缺少 `b694fe2`，还需取得同版增量包或包含对战的源码。已包含这一提交的工作树可直接运行，无需重复导入。

## 二、五分钟试玩路线

1. 在工程根目录执行 `godot --headless --path . --import`。用 Godot 编辑器导入 `project.godot`，按 F5 从 `scenes/city.tscn` 启动。手工测试用独立测试档，避免在真实进度中扣材料。
2. 在单机皇城按 **M → 2** 或点「精灵对战」。M → 1 仍是五波演武场。选择 1v1 或 2v2，点上方站位，再从随身、寄养或陪练中选精灵。只有初始水滴猫也能用临时陪练试双打。
3. 选自有精灵进入「调整招式」。先选新招，材料技确认消耗后才学习，再点要替换的普通格。检查换下的招式仍可免费换回、同名个体互不影响。
4. 数字键 1–5 选招，点敌方或按左右键指定目标，回车确认。对手可在选阵页点击「换对手」调整。双打每只存活精灵分别下指令，第二只确认前可按退格键撤回首只的选择。同屏双人轮流选招，乙方接手时不显示甲方指令。
5. 从零怒气打到第五格点亮。试一次保留满怒，下一轮再放专属技。回放可切换 1× / 2× 或按空格跳过。核对战报、奖励、升级和退出后皇城原站位。重新读档检查配招是否保留。

**已支持**　人机切磋和本机同屏双人，均支持单打、双打。人机胜利时所有参战的自有精灵各获 50 经验，借用的陪练不计入收藏和奖励。同屏、平局、落败、中途退出均不发经验。

**尚未接入**　跨设备回合对战、联网匹配和排位。目前局域网支持皇城、旷野和精灵花园，联机期间需先离房才能开回合赛。原有即时战斗和主角武器独立运行。

## 三、技能和回合规则

| 机制 | 现行规则 |
| --- | --- |
| 普通格 | 每只精灵有 12 个普通招式，出战固定带 4 个且不能重复。初始为本族基础技、疾袭、铁衣撞、聚气击 |
| 等级 | Lv.6 本族进阶技，Lv.9 汲生，Lv.12 扫千军，Lv.18 本族高阶技，Lv.24 乘胜追击。领悟后手动装备 |
| 材料 | 潮露果 ×1 学回春藤，水母凝珠 ×1 学凝珠潮汐，沙蟹甲片 ×1 学甲片突刺。分别来自药草堂或家园、河流灯水母、沙滩沙蟹 |
| 怒气 | 每只独立从 0 积至 100。普通招式实际出手 +25，聚气击另加 12。群攻只按一次出手计算。实际扣血时增加 `max(1, round(70 × 扣血量 / 最大生命))`，护盾吸收和溢出伤害不计 |
| 专属格 | 第五格满怒后在下一次选招时可用，也可暂存。释放后清空。界面 1–5 对应代码槽位 0–4 |
| 行动顺序 | 先手技优先，其余按速度降序，同速时双方逐轮交换先手。先倒下者跳过，单体目标先倒下时自动转火。全队倒下即负，第 30 轮后比较各队剩余生命百分比之和 |
| 克制 | 水克火、火克草、草克岩、岩克水。克制 ×1.5，受制 ×0.67，无属性 ×1。行动前护盾、破绽或生命变化会影响最终伤害 |

| 族群 | 专属第五技 | 关键效果 |
| --- | --- | --- |
| 水滴猫 | 沧海映月 | 群攻，回复实际伤害的 45% |
| 小火狐 | 九尾焚心 | 单体，目标生命不超过一半时增伤 50% |
| 草芽兔 | 万木逢春 | 单体攻击，存活队员各回复 26% 最大生命 |
| 岩壳虫 | 千峰镇岳 | 单体攻击，全队获得 25% 最大生命护盾 |
| 树妖 | 森罗万象 | 群攻，施加破绽，使下一次受击伤害提高 30% |
| 灯水母 | 鲸灯引潮 | 群攻，自身获得 12% 生命护盾，另一名存活队友 +35 怒 |
| 沙蟹 | 断岳金钳 | 单体，无视护盾和一半防御 |

## 四、改功能时从哪里入手

| 先看这里 | 职责与容易出错的地方 |
| --- | --- |
| `tools/port_guide.gd`、`tools/duel/hall.gd` | 皇城入口和面板生命周期。复用 `GameState.open_panel()` / `close_panel()` 暂停与恢复，退出后仍在皇城。战斗音乐切换见 `tools/music.gd` 的 `duel()` |
| `tools/duel/lobby.gd`、`tools/duel/skills.gd` | 选阵、陪练、学习、替换普通格。自有精灵按原字典实例识别，同族同名不等于同一只。双打同队不能重复上同一个体 |
| `data/duel_skills.json`、`tools/duel/book.gd` | 回合招式单独配置。调整等级、威力、材料和冷却看数据表。新增技能还要查 `_load()` 组池、`EFFECTS`、`SHORT`、图标和测试。普通池内每族有 3 个族群招式与 9 个共享招式，另有 1 个专属技 |
| `tools/duel/battle.gd` | 纯回合逻辑。查 `order()` 与 `can_cast()` 校验槽位和合法目标，`resolve()` 校验双方指令、排序并产出事件快照。伤害、状态、怒气与电脑决策分别看 `_damage()`、`_hit()`、`_support()`、`_rage()`、`computer()` |
| `tools/duel/contest.gd` | `pick()` 返回 `invalid / next / pass / ready`。只在双方指令完整时调用 `play_round()`。人机由电脑补齐对方指令，同屏需换边。结算入口 `settle()` 带防重复和写档回滚 |
| `tools/duel/` 中的 `board.gd`、`stage.gd`、`court.gd`、`style.gd` | 选招、换边遮挡、回放、战报、血条、场地与特效。规则层在回合开始播放前已算完结果，界面按事件的 `after` 快照推进。跳过动画、重绘、看战报都不应再次计算伤害 |
| `tools/game_state.gd`、`tools/pet_data.gd` | 每级所需经验为当前等级 ×20。`_gain_exp(amount, recipient)` 给指定个体加经验，默认沿用当前跟随者。升级后由 `PetData.refresh_growth()` 更新形态和属性 |

**不要混淆两套战斗。** 实时野外与演武场继续读取 `data/skills.json`。回合战使用 `tools/duel/stage.gd` 展示场地，皇城和野外的等距渲染由 `tools/pixel/stage.gd` 负责。涉及公共渲染时先检查协作者的光影提交。

### 存档兼容

沿用版本 8，持久化位置在 `caught` 或 `storage` 对应个体里。以下是学会凝珠潮汐并把它装入第三格的示例。

```json
{
  "duel": {
    "learned": ["pearl"],
    "slots": ["watercat_jet", "swift", "pearl", "pulse"]
  }
}
```

- `learned` 保存材料学会的招式。等级解锁按当前等级计算，专属技按族群计算。缺字段的旧档会补齐合法普通格。不要把战斗生命、怒气、护盾、冷却或临时陪练写入原始精灵。
- `Book.change()` 同时处理材料和配招。材料与现有背包共用 `dewfruit` 和 `reef_materials`，付费学习只扣一次。保存失败要回滚，不能把已学招式写到同名的另一只精灵上。升级、进化、寄养、取回后核对原精灵的配置和跟随者。
- Windows 正式存档在 `%APPDATA%\WhaleRealm\`，包括 `save.json`、`save.json.bak` 和 `controls.json`。自动回归使用隔离目录，不要把真实存档、密钥或本机缓存打进接手包。

## 五、验收依据和复测命令

以下命令从工程根目录运行。PowerShell 里的 `$godot` 可换成本机控制台程序的绝对路径，图形测试需要可用桌面和图形驱动。

```powershell
$godot = 'Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
& ./tests/run.ps1 -Godot $godot -Graphics -Suite duel,duel_ui
# 合入 4f2391b 后加测光影和天气
& ./tests/run.ps1 -Godot $godot -Graphics -Suite lighting,pixel_render,weather
# 全量常规测试
& ./tests/run.ps1 -Godot $godot -Graphics
```

| 实测对象 | 已有结果 |
| --- | --- |
| 本地游戏版 `b694fe2` | Windows 下 30 组常规图形测试通过。对战规则 517 项，含七族、三档等级、单双打共 294 场模拟。真实键鼠流程 41 项通过 |
| 本地 Windows 导出程序 | 发布检查 226 项通过。独立测试档重启两次，验证材料技、经验、进化、寄养、取回和同名个体隔离 |
| `b694fe2` 与光影版 `4f2391b` 的临时合并副本 | 无文件冲突。在独立目录中通过 **31 组全量图形回归**，包括 `duel` 517 项、`duel_ui` 41 项、`lighting` 107 项、`pixel_render` 152 项、`weather` 53 项。GitHub 上仍保留原分支状态 |

上述 226 项发布检查针对本地回合对战版。光影试合并快照交付源码，未重新发布 Windows 程序。导出时查 `export_presets.cfg` 的 Windows Desktop 预设和 `data/*.json`。按 `README.md` 的 Windows 导出步骤，从包外运行 `tests/check_release.gd`。全量回归不会自动执行发布包检查。

## 六、接下来可以做什么

- 用户要求先做出核心机制。接到新任务后以用户最新需求为准。若反馈是平衡问题，可记录各等级首次满怒的回合、专属技释放率、对局长度及材料技使用率。现有 294 场模拟验证能否正常结算，不代表七族胜率已经平衡。
- 若之后要求跨设备对战，先确认 2v2 是两名玩家各带两只，还是四名玩家各带一只。可复用回合规则，在房主端验证出战资格、收齐指令、结算并下发快照。断线、超时、换边保密与奖励归属仍需设计和测试。
- 项目总览见 `docs/AI_HANDOFF.md`，玩家规则见 `docs/精灵回合对战.md`，实机双打截图见 `docs/duel.png`。历史设计资料与当前代码有出入时，以用户最新要求、当前代码及复测结果为准。
