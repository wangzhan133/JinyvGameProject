# 鲸域

《鲸域》是一款用 Godot 4.7 和 GDScript 开发的 2D 俯视像素 RPG。你从鲸落港出发，带着精灵探索平原与树林。在即时战斗中，你可以和伙伴合力击败对手，也可以让伙伴留手，趁捕捉率升高时投球收服它。

![鲸域精灵战斗演示](docs/精灵战斗风格-演示.gif)

## 运行项目

1. 安装 Godot 4.7.x，项目开发使用 4.7.2。
2. 在 Godot 项目管理器中导入仓库根目录的 [project.godot](project.godot)，等待首次资源导入完成。
3. 按 F5 运行项目，从[鲸落港](scenes/city.tscn)开始冒险。

如果已将 Godot 加入 PATH，也可以在仓库根目录执行 `godot --path .`。

## 局域网联机与聊天

使用同一版本的游戏，最多 **4 人**（含房主）一起探索。每位玩家在自己的电脑上进入鲸落港。

1. **创建房间**　按 **Esc → 局域网联机**，填写昵称，点击「创建房间」。默认游戏端口为 UDP 24870。
2. **加入房间**　队友打开相同菜单，在「附近的房间」中点击加入。若没有发现房间，输入房主面板上的局域网 IPv4 地址和端口。多网卡电脑可点「切换」选择与队友同网段的地址，点地址即可复制。
3. **组队出港**　各自在港内选好伙伴和装备。房主从城门或港口指南前往平原、树林，全队随行。房主按 **M** 带队回港，队友可从 Esc 菜单随时离房。新成员在全队回港后加入。
4. **队伍聊天**　按 **Enter** 或点左下角的聊天按钮，输入后回车发送，按 **Esc** 取消。每条最多 80 字，打开聊天框可翻看最近 60 条消息。切换地图保留消息，离房时清空。

战斗中右键标记全队共享，队友和伙伴可以合力压低目标生命。击败和清图奖励每人各得一份。捕捉成功时，投球者获得精灵和捕捉奖励，其他队员获得对应击败奖励。投球和使用潮露果只消耗本人的物品，进度保存在各自电脑上。

联机时聊天和菜单不会暂停战斗。队友仍在战斗时，倒下的角色会在 8 秒后恢复一半生命。全员倒下或房间解散时回港。行囊在港内整理，家园与竞技场需离房后进入。

若连接超时，确认双方处于同一局域网、路由器允许设备互访，并检查防火墙是否允许游戏使用所选 UDP 端口。自动发现另用 UDP 24871。

## 第一次出港

1. 从鲸落港向南走，到南门按 **F** 进入平原。北门通往树林。
2. 用鼠标右键标记一只小火狐，伙伴会优先攻击它并留血。如果同行的是树妖，先按 **R** 切换到进攻模式。
3. 观察目标的捕捉率。捕捉率升高后，停止普攻，朝目标按 **Q** 投球。
4. 按 **Tab** 查看新伙伴、调整编队，按 **M** 回港。完成首次精灵进化后，野外会开放精英追猎，可以捕捉二阶伙伴。


## 默认操作

| 操作 | 键位 |
| --- | --- |
| 移动 | WASD 或方向键 |
| 普攻 / 标记目标 | 鼠标左键或 J / 鼠标右键 |
| 闪避 / 战技 | 空格 / E |
| 伙伴指令 / 投球 | R / Q |
| 使用潮露果 | C |
| 交互 / 背包 | F / Tab |
| 港口指南 / 野外回港 | M |

按 **Esc** 打开暂停菜单，在控制设置中修改键位。自定义键位保存在 `user://controls.json`。

## 开发导航

| 入口 | 用途 |
| --- | --- |
| [scenes/](scenes/) | 城镇、野外等场景 |
| [tools/game_state.gd](tools/game_state.gd) | 游戏进度、伙伴数据和存档 |
| [tools/combat/](tools/combat/) · [tools/skills/](tools/skills/) | 战斗逻辑与技能实现 |
| [tools/input_config.gd](tools/input_config.gd) | 默认键位与自定义按键 |
| [tools/lan/](tools/lan/) | 房间发现、队伍聊天、场景切换、战斗同步与奖励结算 |
| [assets/](assets/) · [data/](data/) | 游戏资源与数据 |

项目采用 640 × 360 的内部视口，默认窗口为 1280 × 720，使用等比缩放和 GL Compatibility 渲染器。按 Esc 进入设置可调整分辨率和界面比例。

## 回归测试

首次导入资源后，在仓库根目录分别运行以下命令，依次检查冒险与装备、战斗、操作设置、精灵战斗风格、竞技场、显示设置和河滩栖息地。

```sh
godot --headless --path . --script res://tests/check_adventure.gd
godot --headless --path . --script res://tests/check_combat.gd
godot --headless --path . --script res://tests/check_controls.gd
godot --headless --path . --script res://tests/check_pet_styles.gd
godot --headless --path . --script res://tests/check_trial.gd
godot --headless --path . --script res://tests/check_display.gd
godot --headless --path . --script res://tests/check_riverbank.gd
```

联机回归需在两个终端中依次启动房主与客机，第二条命令在房主启动后 14 秒内执行。测试仅使用内存中的游戏进度，覆盖聊天、移动、捕捉、结算、切图、断线与重新加入。

```sh
godot --headless --path . --script res://tests/check_lan.gd -- host 24980
godot --headless --path . --script res://tests/check_lan.gd -- guest 24980
```

## Windows 导出验证

安装匹配的 Godot 导出模板后，在仓库根目录用 PowerShell 运行以下命令。测试从构建目录读取单文件程序中的资源，避免源目录里的同名文件掩盖缺失资源。脚本使用内存中的测试进度，检查数据表、图集、着色器、音效及五个场景中的关键操作。

```powershell
$buildDir = New-Item -ItemType Directory -Path build -Force
$appFile = Join-Path $buildDir.FullName 'whale_realm.exe'
$checkFile = (Resolve-Path -LiteralPath 'tests/check_release.gd').Path
godot --headless --path . --export-release 'Windows Desktop' $appFile
if ($LASTEXITCODE -ne 0) { throw '导出失败' }
godot --headless --path $buildDir.FullName --main-pack $appFile --script $checkFile
if ($LASTEXITCODE -ne 0) { throw '导出验证失败' }
```

## 设计文档

- [游戏框架总览](docs/鲸域-游戏框架总览.md)
- [战斗模式设计](docs/战斗模式设计-v1.md)
- [精灵战斗风格设计](docs/精灵战斗风格设计-v1.md)
- [暂停菜单与改键实现记录](docs/暂停菜单与改键-落地记录.md)
