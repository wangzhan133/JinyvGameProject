# 鲸域

《鲸域》是一款用 Godot 4.7 和 GDScript 开发的 2D 俯视像素 RPG。你从鲸阙皇城出发，带着精灵探索平原与树林。在即时战斗中，你可以和伙伴合力击败对手，也可以让伙伴留手，趁捕捉率升高时投球收服它。

![七族精灵的三阶行走动画](docs/鲸域-七族精灵行走.gif)

## 运行项目

1. 安装 Godot 4.7.x，项目开发使用 4.7.2。
2. 在 Godot 项目管理器中导入仓库根目录的 [project.godot](project.godot)，等待首次资源导入完成。
3. 按 F5 运行项目，从[鲸阙皇城](scenes/city.tscn)开始冒险。

如果已将 Godot 加入 PATH，也可以在仓库根目录执行 `godot --path .`。

## 昼夜与天气

皇城、平原、树林和安澜居共用一个时钟。现实约 16 分钟走完一昼夜，单人暂停时停表。晴天、多云和小雨按三日预报循环，日落后宫灯亮起，晴夜野外可见流萤。天气不改变战斗数值，竞技场保留原有照明。

单人在皇城按 **M → 天时** 查看预报，按 **1–4** 或点击按钮等到清晨、白天、黄昏或夜晚。休息免费，农田仍按原有冒险规则生长。时钟跟随存档，旧档从上午九点开始。联机时房主决定全队天色，客机离房后继续自己的时间。

## 场景配乐

鲸阙皇城循环播放《柳下皇城》。平原、树林和安澜居首次进入时分别从《双桥踏青》《金叶回旋》《纸鸢逐风》开始，三首轻快的纯音乐依次轮播。

野怪警戒或试炼开始后切入《破浪鸣鼓》。摆脱追击后，战鼓再响约 4 秒，随后续播刚才的探索曲。清场、完成追猎或试炼获胜会响起《鼓吹凯还》。联机只跟随自己所在的地图。

在 **Esc → 设置** 分别调节音乐和音效，拖到 0% 可单独静音。查看[曲目和采样来源](docs/鲸域-配乐.md)。

## 局域网联机与聊天

使用同一版本的游戏，最多 **4 人**（含房主）一起探索。每位玩家在自己的电脑上进入鲸阙皇城。

1. **创建房间**　按 **Esc → 局域网联机**，填写昵称，点击「创建房间」。默认游戏端口为 UDP 24870。
2. **加入房间**　队友打开相同菜单，在「附近的房间」中点击加入。若没有发现房间，输入房主面板上的局域网 IPv4 地址和端口。多网卡电脑可点「切换」选择与队友同网段的地址，点地址即可复制。
3. **自由出城**　每人都能从城门或皇城指南独自前往平原、树林，按 **M** 单独回城。Esc 联机面板会显示每个人所在的地图。进入同一地图即可会合，最后一人离开后这张地图的探索结束。房主在野外时，新队员也能从皇城加入。
4. **队伍聊天**　按 **Enter** 或点左下角的聊天按钮，输入后回车发送，按 **Esc** 取消。每条最多 80 字，打开聊天框可翻看最近 60 条消息。切换地图保留消息，离房时清空。

聊天全房间可见。**同一地图内**共享右键标记、击败掉落和清图奖励，任何队员都能接取已开放的追猎。捕捉成功时，投球者获得精灵和捕捉奖励，同图队友获得协作经验和能量币。投球和使用潮露果只消耗本人的物品，进度保存在各自电脑上。

联机时聊天和菜单不会暂停战斗。野外按 **Tab** 直接打开装备页，换装立即同步给房主。换宠、放生和加点仍在皇城进行。同图还有队友站立时，倒下的角色会在 8 秒后恢复一半生命。一张地图全员倒下时，只有该图队员回城。解散房间后，所有人回城。家园与竞技场需离房后进入。

若连接超时，确认双方处于同一局域网、路由器允许设备互访，并检查防火墙是否允许游戏使用所选 UDP 端口。自动发现另用 UDP 24871。

## 第一次出城

1. 从鲸纹广场向南，到朱雀门按 **F** 进入平原。向北沿台阶到玄武门可去树林。向西直走是潮汐商店和药草堂，向东直走是精灵仓库和进化祭坛。按 **M → 查看舆图** 可查看当前位置和各处地名。
2. 用鼠标右键标记一只小火狐，伙伴会优先攻击它并留血。如果同行的是树妖，先按 **R** 切换到进攻模式。
3. 观察目标的捕捉率。捕捉率升高后，停止普攻，朝目标按 **Q** 投球。
4. 按 **Tab** 查看新伙伴、调整编队，按 **M** 回城。完成首次精灵进化后，野外会开放精英追猎，可以捕捉二阶伙伴。


## 冒险行囊

在皇城、平原、树林、安澜居和竞技场都可以按 **Tab → 装备** 穿戴、替换或卸下已有装备，无需脱战。点击左侧穿戴槽可直接选中当前装备。改变生命上限时保留当前生命比例，竞技场强化继续生效。安澜居的农田管理从右下角按钮进入。

按 **Tab** 打开行囊。左侧查看角色与伙伴，点穿戴槽可定位到对应装备。右侧按「全部、装备、道具、精灵、图鉴」切换，物品格只显示实际持有的物品。按 **1–6** 快速切换出战精灵。点击物品栏上方的 **技能** 可加点、查看战技说明或重置。

### 武器与战技

新旧存档都自带木弓和潮汐短剑。切换武器时会中断原来的攻击动作，角色预览和场景外观立即更新。同图队友也能看到持械外观和攻击动作。

| 装备 | 左键或 J 普攻 | E 战技 |
| --- | --- | --- |
| 木弓 | 拉弓后松弦射出一支箭 | 箭雨，向前方扇形射出五支箭 |
| 潮汐短剑 | 朝目标挥砍，剑刃扫到目标时命中 | 回旋斩，攻击周围敌人 |
| 徒手 | 近身出拳 | 保留回旋斩 |

攻击在起手时锁定鼠标方向。按住普攻可以连续攻击，按空格闪避可以打断尚未出手的动作。

## 玩家升级与技能树

玩家从 1 级开始，最高 16 级。击败普通野怪获得 **12** 点玩家经验，击败追猎精英获得 **40** 点。联机时同图玩家各得一份。竞技场五波全胜后，平潮、涨潮、大潮分别奖励 60、96、144 点玩家经验。捕捉、协助捕捉与清图保留原有伙伴奖励。

首次升级需要 36 经验，之后每级需求增加 12。升级会结转经验，每升一级获得 **1 个技能点**。按 **Tab → 技能** 选中节点，点击「学习」消耗 1 点。每条路线依次学习，脱战后可免费重置，确认后返还全部已用点数。联机时在城内加点。

| 路线 | 各阶新增效果 | 满阶总加成 | 满阶额外效果 |
| --- | --- | --- | --- |
| 破浪 | 普攻和战技伤害 +2%、4%、7%、11%、18% | +42% | 常态战技冷却缩短 1 秒 |
| 磐礁 | 生命上限 +3、6、10、16、25 | +60 | 击败怪物回复 4 点生命 |
| 逐潮 | 潮汐获取量 +4%、7%、11%、16%、22% | +60% | 涨潮从 8 秒延长至 10 秒 |

旧存档会从玩家 1 级开始，保留原有精灵、装备和物品。局域网成员需使用相同版本。

## 默认操作

| 操作 | 键位 |
| --- | --- |
| 移动 | WASD 或方向键 |
| 普攻 / 标记目标 | 鼠标左键或 J / 鼠标右键 |
| 闪避 / 战技 | 空格 / E |
| 伙伴指令 / 投球 | R / Q |
| 使用潮露果 | C |
| 交互 / 背包 | F / Tab |
| 皇城指南 / 野外回城 | M |

按 **Esc** 打开暂停菜单，在控制设置中修改键位。自定义键位保存在 `user://controls.json`。

## 开发导航

| 入口 | 用途 |
| --- | --- |
| [scenes/](scenes/) | 城镇、野外等场景 |
| [tools/game_state.gd](tools/game_state.gd) | 游戏进度、伙伴数据和存档 |
| [tools/combat/](tools/combat/) · [tools/skills/](tools/skills/) | 战斗逻辑与技能实现 |
| [tools/input_config.gd](tools/input_config.gd) | 默认键位与自定义按键 |
| [tools/music.gd](tools/music.gd) · [assets/music/](assets/music/) | 场景配乐、战斗过渡和音量控制 |
| [tools/player_skills.gd](tools/player_skills.gd) · [tools/bag_skills.gd](tools/bag_skills.gd) | 玩家成长、技能树规则和加点界面 |
| [tools/lan/](tools/lan/) | 房间发现、队伍聊天、场景切换、战斗同步与奖励结算 |
| [assets/](assets/) · [data/](data/) | 游戏资源与数据 |

项目采用 640 × 360 的内部视口，默认窗口为 1280 × 720，使用等比缩放和 GL Compatibility 渲染器。按 Esc 进入设置可调整分辨率和界面比例。

## 回归测试

首次导入资源后，在仓库根目录分别运行以下命令，依次检查冒险与装备、玩家技能树、武器动作、战斗、操作设置、精灵战斗风格、竞技场、显示设置、河滩栖息地、皇城入口、精灵动作、血条头像和昼夜天气。

```sh
godot --headless --path . --script res://tests/check_adventure.gd
godot --headless --path . --script res://tests/check_player_skills.gd
godot --headless --path . --script res://tests/check_weapons.gd
godot --headless --path . --script res://tests/check_combat.gd
godot --headless --path . --script res://tests/check_controls.gd
godot --headless --path . --script res://tests/check_music.gd
godot --headless --path . --script res://tests/check_pet_styles.gd
godot --headless --path . --script res://tests/check_trial.gd
godot --headless --path . --script res://tests/check_display.gd
godot --headless --path . --script res://tests/check_riverbank.gd
godot --headless --path . --script res://tests/check_capital.gd
godot --headless --path . --script res://tests/check_companion_walk.gd
godot --headless --path . --script res://tests/check_hud.gd
godot --path . --script res://tests/check_weather.gd
```

检查移动攻击贴图时，运行 `godot --path . --script res://tests/check_weapons.gd`。图形模式会额外检查八个朝向、四个步行帧的角色轮廓和衣摆接缝。

联机回归需在两个终端中依次启动房主与客机，第二条命令在房主启动后 14 秒内执行。测试仅使用内存中的游戏进度，覆盖聊天、移动、捕捉、结算、切图、断线与重新加入。

```sh
godot --headless --path . --script res://tests/check_lan.gd -- host 24980
godot --headless --path . --script res://tests/check_lan.gd -- guest 24980
```

四人分图测试同时运行以下四个进程，检查三张地图并行、同图协作、异图隔离和分队回城。

```sh
godot --headless --path . --script res://tests/check_lan_groups.gd -- host 24981
godot --headless --path . --script res://tests/check_lan_groups.gd -- east 24981
godot --headless --path . --script res://tests/check_lan_groups.gd -- west 24981
godot --headless --path . --script res://tests/check_lan_groups.gd -- north 24981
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
