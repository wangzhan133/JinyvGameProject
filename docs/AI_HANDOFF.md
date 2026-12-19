# 鲸域 · AI 开发交接

**先核对版本，再继续开发。** 截至 2026-12-19，本地 `develop` 含精灵回合对战 `b694fe2`。[远端 develop](https://github.com/wangzhan133/JinyvGameProject/tree/develop) 停在光影更新 `4f2391b`，远端 `main` 为 `4bf440e`。两条进度分别基于 `ca471ae`。要同时取得两者，请先读 [精灵对战版交接与恢复步骤](AI_HANDOFF_DUEL.md)。后续以实际提交、代码和测试为准。

> 给接手的 AI　先核对工作树和分支，读完下方的试玩路线，再按用户最新任务选模块。用户希望保留古风像素风格，转动镜头时建筑各面和人物朝向都自然，移动攻击时身体与装备完整。另有协作者负责画质，改动共用渲染文件前先看差异，保留对方的工作。

## 1. 从干净环境开始

《鲸域》是 Godot 4.7.2 标准版、GDScript、GL Compatibility 的 2D 等距像素 RPG，支持单人及 1–4 人局域网。运行资源已入库，首次启动无需重画图集、安装 Python 或寻找参考视频。

在新目录执行下列命令。已有克隆先运行 `git status -sb`、`git worktree list` 和 `git fetch origin`，进入已有的 `develop` 工作树核对差异。工作树干净且能快进时，可用 `git pull --ff-only origin develop`。不要用重置或强推覆盖协作者的提交。

```sh
git clone --branch develop https://github.com/wangzhan133/JinyvGameProject.git
cd JinyvGameProject
git status -sb
git log -4 --oneline
godot --headless --path . --import
godot --path .
```

也可在编辑器导入根目录的 [project.godot](../project.godot)，等待导入完成后按 F5。主场景为 [city.tscn](../scenes/city.tscn)。首次排错先看控制台第一条脚本错误和自动加载项。如果只有碰撞、没有地面，检查 `PixelStage` 和图形环境。无图形模式会跳过实际画面合成。

**保护原存档。** Windows 使用 `%APPDATA%\WhaleRealm\`。手工测试读档、回档、战斗或经济前，先备份或使用独立系统用户目录。自动回归优先用 [tests/run.ps1](../tests/run.ps1)，它为每个进程创建独立测试档。仓库不包含玩家存档、编辑器缓存和 Windows 可执行程序。

## 2. 用一轮试玩确认进度

| 路线 | 操作与预期 |
| --- | --- |
| 精灵回合对战 | 皇城 M → 2，可从随身、寄养或陪练选阵，1v1 与 2v2 均支持人机和同屏双人。检查四格配招、独立怒气和专属第五技。详见[回合对战说明](精灵回合对战.md)。 |
| 鲸阙皇城 | WASD 或方向键移动，Z / X 转镜，滚轮缩放。看站姿、起跑、反向转身、收步和空格闪避。四面屋檐、门窗与碰撞位置应一致。 |
| 精灵花园 | 绕到承天殿后青瓦门按 F，或从 M 菜单入园。门内外告示可看名册，点击散步的精灵查看详情。同名个体分别保留，出战伙伴只出现一次。按 M 或从南门返回。 |
| 无尽旷野 | 由朱雀门向南过望潮桥按 F 出城。按 Tab 随时换装，试一次移动中瞄准、背向目标攻击和转镜后收招。木弓用鼠标左键，J 普攻，E 战技。 |
| 捕捉与成长 | 右键标记，停下手动攻击，指向目标按 Q。自动近战与伙伴会给标记目标留 1 点生命。随身满 6 只后新捕获的精灵自动寄养。每击败或捕捉 6 只普通精灵完成一轮探索。 |
| 安澜居与演武场 | 单人进家园按 B 放置、移除建筑，检查地块与鼠标对齐。演武场为五波挑战。两处使用固定镜头，返回皇城应恢复原镜头。 |

[八向站姿](traveler.png) · [皇城四向建筑](architecture.png) · [望潮桥](bridge.png) · [精灵花园](garden.png) · [名册](garden-book.png) · [详细操作](../README.md#常用操作)

## 3. 最近完成的内容

| 游戏提交 | 已经落地的功能 | 排查入口 |
| --- | --- | --- |
| `412bd01` | 墨蓝短甲、束发、鲸尾披风、八向走跑、急停与闪避。横移和回身出招分开处理上身和腿，头像、行囊、倒影同步更新。 | [人物控制](../tools/hero.gd)、[关节与握点](../tools/pixel/travel_pose.gd)、[持械动作](../tools/combat/weapon_pose.gd) |
| `e6c6fe4`、`6911b75` | 木弓准星与箭道校准、短剑四段挥砍与回旋、双月长枪连击与破晓。长枪距离已经翻倍。 | [近战判定](../tools/combat/targeting.gd)、[弓箭轨迹](../tools/combat/shot.gd)、[地面范围](../tools/combat/strike_area.gd) |
| `bb025ea` | 精灵仓库接入独立平原花园，支持出入、散步、名册、筛选和跟随观赏。 | [花园](../tools/garden.gd)、[名册](../tools/garden_book.gd)、[散步](../tools/world/garden_walk.gd) |
| `c6c577f`、`600dd52` | 皇城十处古风建筑重做，南侧望潮桥成为野外出口，支持转镜。 | [皇城坐标](../tools/capital.gd)、[场景交互](../tools/city.gd)、[桥体](../tools/pixel/stone_bridge.gd) |
| `cc139ff`、`4927a8d` | 接入等距渲染、按种子生成的旷野、约 16 分钟一昼夜、天气、六首配乐、九类地形脚步声和血条头像。 | [天时](../tools/sky_clock.gd)、[天气](../tools/weather.gd)、[配乐](鲸域-配乐.md)、[脚步声](鲸域-地形脚步.md) |

**地图版本容易混淆。** 当前正式野外只有 [wild.tscn](../scenes/wild.tscn)，平原和树林已在同一片连续旷野中。[世界舆图与双副本布局](世界舆图提案/地形规划说明.md)仍是评审稿，有独立的 `.gdignore`。如要继续设计世界地图，先由用户确认布局与接入方式。旧[框架总览](鲸域-游戏框架总览.md)里的地图名称、截图和部分调用关系早于重构。

## 4. 修改前要知道的约定

### 精灵回合对战

[专项交接](AI_HANDOFF_DUEL.md) 包含源码包和增量包的使用方法、七族专属技、存档字段和回归步骤。

- 在 `tools/port_guide.gd` 打开独立面板。新玩法在 [tools/duel](../tools/duel/) 内。`book.gd` 读取 [duel_skills.json](../data/duel_skills.json)，区分四格普通招式与满怒专属技。`battle.gd` 统一校验和结算回合，`contest.gd` 管理选招顺序、撤回、换边与奖励。
- 不改变原有野外、伙伴和演武场的技能表。精灵可选字段 `duel.learned` 和 `duel.slots` 跟随个体保存。沿用版本 8，旧档缺字段时自动补齐。局域网房间内暂不开放此模式。

### 人物与战斗

- **丢贴图或武器突然消失。** 从 [stride.gd](../tools/pixel/stride.gd) 的 `CLIPS` 查真实列号。走路 16 帧、跑步 12 帧，后半周期分别使用 65–72、73–78。49–64 是倒地相关姿态，79 是闪避。把所有大于等于 49 的帧都隐藏会重现丢图。走跑基础播放速率为每秒 20 帧，闪避仍为 0.16 秒。
- **腰部断开、脚在滑、换向跳帧。** [图集布局](../tools/pixel/traveler.gd)的单格为 144 × 112，脚点在 (72,104)。五个朝向加镜像组成八向。每个方向有 80 格徒手底图、80 格持枪底图，另有 41 格独立战斗姿态。战斗格左右两半分别放腿和上装。检查 `Pose.body_index()`、`WeaponPose._legs()`、`hero.gd` 的 `show_motion()` 与 [倒影](../tools/pixel/stage.gd) 是否取到同一进度。
- **命中与画面偏离。** `hero.gd` 的 `_begin_attack()`、`_advance_attack()` 管理攻击，`weapon_pose.gd` 的 `contact_time()` 决定接触时刻。近战轮廓和命中都读 `targeting.gd`。长枪普攻长 80、全宽 28，破晓长 136、全宽 18。代码里的宽度 14 和 9 为半宽，`SHAFT_REACH = 40` 只控制实体枪杆。短剑半径 36、扇角 136°，回旋斩半径 34。木弓在松弦前可改瞄准方向，离弦后按 [arrow.gd](../tools/arrow.gd) 的既定路径飞行。
- **调整美术。** 修改 [五官与发饰](../tools/pixel/artwork/traveler_face.gd)、[衣甲与四肢](../tools/pixel/artwork/traveler_model.gd)或关节后，[重新烘焙](../tools/build_traveler.gd)并导入 `assets/pixel/traveler.png`。只改生成器不会更新玩家看到的成品。正式图集共 1007 格，末两格是商人。独立导出另有 64 张动作表、32 张站姿和 `frames.json`，详见[素材导出](pixel-rendering.md#旅人素材与导出)。

### 地图、存档和联机

| 领域 | 入口与边界 |
| --- | --- |
| 皇城、镜头 | [stage.gd](../tools/pixel/stage.gd) 负责画面合成，[lens.gd](../tools/pixel/lens.gd) 处理屏幕与地图的正逆变换。逻辑碰撞仍在二维地图上，门口坐标按脚点计算，角色节点比脚点高 8 单位。改入口时同步核对 F 交互、M 舆图和四个转镜方向。 |
| 旷野 | [land.gd](../tools/world/land.gd) 按 `world_seed` 生成地形，[wild.gd](../tools/world/wild.gd) 维护玩家周围 5 × 5 区块的并集。变更地形公式可能改变旧档地貌。卸载区块不应产生击败奖励或探索进度。 |
| 存档、精灵与装备 | [game_state.gd](../tools/game_state.gd) 的存档版本为 8。改字段时一起看 `_snapshot()`、`_valid_save()`、`_restore()`。花园复用 `caught`、`storage`、`pet_index`，散步坐标不写进存档。装备随时可换，生命按比例保留，换武器会中断当前攻击。 |
| 家园、竞技场与养成 | [home.gd](../tools/home.gd) 和 [yard.gd](../tools/world/yard.gd) 管理家园，注意旧格号与存档失败回滚。[arena.gd](../tools/arena.gd) 管理演武场，[player_skills.gd](../tools/player_skills.gd) 管理玩家技能。精灵、性格和技能数据在 [data](../data/) 下。 |
| 联机 | [session.gd](../tools/lan/session.gd) 使用 `WhaleRealm/12`，游戏和发现端口分别为 UDP 24870、24871。房主结算伤害与奖励，客机回放。联机开放皇城、旷野和花园，私人名册只对本人可见。跨地图查找用 `Lan.members()`。 |
| 联机步幅 | [world.gd](../tools/lan/world.gd) 的 `travel` 传地面步幅方向，`foot` 按协议的 8 格走路、6 格跑步、5 格闪避换算。修改动画长度后要核对 `_frame_scale()` 的收发两端。 |

## 5. 验收与下一步

以下命令在仓库根目录的 PowerShell 中运行。把 `$godot` 换成本机 Godot 4.7.2 控制台程序的完整路径，或将它加入 PATH。按改动范围选择测试。图形测试需要可用的桌面和显卡。

```powershell
$godot = 'Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
# 精灵回合对战
& ./tests/run.ps1 -Godot $godot -Graphics -Suite duel,duel_ui
# 旅人和武器
& ./tests/run.ps1 -Godot $godot -Graphics -Suite traveler,weapons,strikes,handling,hud
# 主城、花园与跨图联机
& ./tests/run.ps1 -Godot $godot -Graphics -Suite architecture,capital,bridge,garden,lan,lan_garden,lan_groups
# 全量图形回归，日志保存在 build/test-*/
& ./tests/run.ps1 -Godot $godot -Graphics
```

**交接时的验证记录。** 精灵对战版在 Windows 下通过全量 30 组图形测试和 226 项发布检查。回合规则测试覆盖七族 294 场，另有键鼠界面测试。以下是上一版旅人的记录。上一版在 Windows 下通过了 28 组常规图形测试。随后从 GitHub 重新克隆 `412bd01`，导入后再次通过人物 1950 项、武器 7874 项、攻击 1141 项、操控 73 项、头像与 HUD 61 项。数字只记录当时覆盖范围，后续以实际测试输出为准。

发布检查独立于常规测试。按 [Windows 导出步骤](../README.md#windows-导出)用同版本导出模板生成程序，指定构建目录和 `--main-pack`，从包外运行 [check_release.gd](../tests/check_release.gd)。本次程序通过 199 项发布检查。源码、正式资源、测试和交接文档在 Git 中，`build/` 与 `.godot/` 被忽略。

**待验证与交接建议**

1. 局域网已做同机双人、四人回环测试，旧版 `e6c6fe4` 和新版交换房主后也核对过走跑进度。尚未在两台物理设备上验证房间发现、不同网卡和真实延迟。条件允许时可优先复测。
2. 若继续精修人物，优先在 0.385×、1× 和 1.75× 下录制侧移拉弓、反向突刺、连续转镜和中断换装。检查足底、手腕、武器、倒影与头顶技能名是否一致。先复现用户指出的问题，再缩小改动范围。
3. 对战机制已可试玩，下一步可以按反馈检查等级与材料技能的强弱。完成新需求后，向用户说明实际修改、验证结果及未测范围。按当次授权决定是否推送，除非用户另有安排，保持 `main` 不变。
