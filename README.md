# 鲸域

《鲸域》是一款支持 1–4 人局域网联机的 2D 等距像素 RPG。带着精灵从鲸阙皇城出发，沿河找灯水母，去沙滩找沙蟹。可以击败它们收集锻造材料，也可以指挥伙伴留手，投球捕捉。回城后能培养精灵、学习战技、打理家园，或进入演武场挑战五波对手。

**开发者从这里开始**　[运行项目](#运行项目) · [开发交接](#开发交接) · [主城接手步骤](#主城接手步骤) · [回归测试](#回归测试) · [渲染与素材](docs/pixel-rendering.md)

![鲸阙皇城的鲸尾广场、两侧月池与环城河](docs/capital.png)

按 **Z / X** 左右转动视角。承天殿采用重檐金瓦，朱雀门两面均有拱券，安澜居入口有粉墙、黛瓦和月洞门。转到建筑背后可以看到后窗和山墙，入口仍在原来的街道一侧。[查看十座建筑和望潮桥的四向外观](docs/architecture.png)

## 运行项目

使用 **Godot 4.7.2 标准版**、GDScript 和 GL Compatibility 渲染器。用项目管理器导入仓库根目录的 [project.godot](project.godot)，等纹理、音效和脚本导入完成，按 **F5**。主场景是 [city.tscn](scenes/city.tscn)。

如果已将 Godot 加入 PATH，可在仓库根目录执行以下命令。第一次拉取或替换大量资源后先做一次导入。

```sh
godot --headless --path . --import
godot --path .
```

正式图集、配乐和音效已随仓库提供，运行无需 Python、素材生成器或参考视频。默认窗口 1280 × 720，画面保持 16∶9。在 **Esc → 设置** 里选择分辨率和界面比例，点「应用」生效。界面可自动适配，也可从 0.25× 到 1.00× 手动调节。

## 场景配乐

鲸阙皇城循环播放《柳下皇城》。无尽旷野与安澜居分别从《双桥踏青》《纸鸢逐风》开始，和《金叶回旋》一起轮播。附近精灵警戒或进入演武场时切入《破浪鸣鼓》。脱战约 4 秒后接着原来的探索曲播放。每完成一轮探索、完成精英追猎或赢得演武场挑战时奏响《鼓吹凯还》。

按 **Esc → 设置** 分别调整音乐和音效。调到 0% 可单独静音。详见[曲目、切换规则和采样来源](docs/鲸域-配乐.md)。

脚步声取决于脚下的路面。沿土路上桥会听到木板声，走下河岸会从沙地、石沿过渡到涉水声。雨洼和积雪只在踩到时发声。脚步随跑动加重，音量由「音效」控制。详见[地形与脚步音源](docs/鲸域-地形脚步.md)。

## 第一次出城

1. 按 **M → 查看舆图** 熟悉皇城。鲸尾广场以西有药草堂、商店和铁砧铺，以东有精灵仓库、进化祭坛、安澜居和演武场。沿御道向南穿过朱雀门，踏上[望潮桥](docs/bridge.png)。从桥心到南岸都可按 **F** 前往旷野。按 **M → 出城 · 旷野** 可直接出发。
2. 出城后向西找木桥。草地、河流、森林、丛林、沙漠、沙滩和海洋相连，边走边生成。河流可以涉水或过桥，走路和闪避都会被海岸挡住。再次出城时同一存档的地貌不变。
3. 接敌后角色会面向锁定目标。要捕捉时，**右键标记**让伙伴和自动近战保留目标最后 1 点生命，松开手动攻击，指向目标按 **Q**。手动攻击仍能击败目标。
4. 每击败或捕捉 6 只普通精灵完成一次探索，结算奖励并催熟农田。伙伴达到 12 级后可解锁二阶精英追猎。单人回城或联机最后一人离开旷野后，本轮遭遇结束。
5. 制作潮鳞甲要击败河里的灯水母和沙滩上的沙蟹，带 **水母凝珠、沙蟹甲片各一份** 去西侧铁砧铺。击败同族精英也能取得材料。

旷野与演武场的左上角显示主角和出战精灵的头像。换宠、进化时更新头像，力竭时头像变暗，回场时恢复。

![雨后渡口的木桥、石岸、深水和岸边草地](docs/shore.png)

### 常用操作

| 场景 | 默认操作 |
| --- | --- |
| 移动 | WASD 或方向键。起步约 0.25 秒加到满速，松键后约 0.14 秒停下 |
| 皇城、旷野、精灵花园 | Z / X 每次转动 90°，滚轮在 0.385× 到 1.75× 间缩放，红针指北 |
| 战斗 | 鼠标左键手动瞄准，J 普攻，E 战技，空格闪避，C 使用潮露果 |
| 伙伴 | R 切换指令，右键标记，Q 投球，1–6 切换出战伙伴 |
| 交互 | F 与附近设施互动，Tab 打开行囊，M 打开皇城指南或回城 |
| 家园 | B 开关建造模式，1–5 选建筑，左键放置，右键移除 |
| 系统 | Esc 打开菜单，联机时 Enter 打开聊天或发送消息 |

### 装备与成长

[八向旅人](docs/traveler.png)默认装备双月长枪。走跑时可以转身攻击，锁定目标后可横移或后撤。转动镜头和移动中出招会保留当前步幅。详见[人物动作与素材导出](docs/pixel-rendering.md#旅人素材与导出)。

按 **Tab** 打开行囊，右侧只显示已获得物品。点左侧穿戴槽可定位当前装备。各场景都可随时换装，生命按原比例换算，演武场强化保留。切换武器会中止当前攻击。

| 武器 | 普攻 | E 战技 |
| --- | --- | --- |
| 双月长枪 | 四段连击，蓝色向前攻击带长 80、宽 28 | 破晓，金色突刺长 136、宽 18，连段中可快速衔接 |
| 潮汐短剑 | 正挥、反手、下劈、上挑，前方 136°，半径 36 | 回旋斩，覆盖身边半径 34 的整圈 |
| 木弓 | 左键射击，拉弓途中可移动鼠标 | 箭雨以中箭为轴射出五支箭，虚线预示飞行方向 |
| 徒手 | 手动出拳 | 回旋斩 |

近战距离以地图逻辑单位计。地面亮边标出攻击范围，目标的受击圆与其相交即可命中。短暂的金弧显示击退前被碰到的边缘。点击精灵时，弓箭会计入身体在画面中的高度。松弦后瞄准标记停在世界中的原位置，飞箭不追踪移动的目标。

锁定时可边后撤边攻击，**J** 和 **E** 优先朝向锁定目标。投球后自动攻击暂停 1.5 秒，聊天、行囊或菜单打开时也会暂停自动出手。

玩家和精灵分别升级。击败普通精灵得 12 点玩家经验，击败追猎精英得 40 点。首次升级需要 36 点经验，之后每级多 12 点。每级获得 1 点，最高 16 级。按 **Tab → 技能** 逐阶学习，脱战后可免费重置。

| 路线 | 五阶各自新增 | 满阶额外效果 |
| --- | --- | --- |
| 破浪 | 伤害 +2%、4%、7%、11%、18% | 常态战技冷却缩短 1 秒 |
| 磐礁 | 生命上限 +3、6、10、16、25 | 每次击败怪物回复 4 点生命 |
| 逐潮 | 潮汐获取量 +4%、7%、11%、16%、22% | 涨潮持续时间延长 2 秒 |

## 精灵花园

![花园入口、桃林、芳草坪和散步的精灵](docs/garden.png)

从鲸尾广场沿承天殿两侧的石径向北，绕到殿后青瓦门，按 **F** 入园。也可从 **M → 精灵花园** 或精灵仓库直接前往。入园后按 **M** 回城，或走到南门按 **F** 离开。单人从花园返回北门前，联机返回各自在广场的集合位置。

- 门内外各有一块[花园告示](docs/garden-book.png)。靠近按 **F** 或直接点击告示，按 **1–6** 选中个体，用方向键或滚轮翻页。名字相同的精灵各自保留，随身与寄养均可筛选。
- 点园内的精灵可以直接看详情。从名册选择「入园找它」或「跟随观赏」可将镜头对准该精灵，移动或按 **F** 返回人物。天气和昼夜与皇城共用，园内没有战斗。
- 出战伙伴也在园里散步。每只精灵只出现一次，存取时保留散步进度。背包最多带 6 只，满包后新捕获的精灵自动寄养。出战伙伴需先在行囊里收回才可寄养。
- 花园直接使用存档中的 `caught`、`storage` 和 `pet_index`。出园不保存临时坐标。联机可以看到队友和各自的出战伙伴，其他收藏与名册仅本人可见。

## 家园与天时

在皇城按 **M → 安澜居**，进入一整块 **78 × 40 格**的院地。下图是建造示例，新存档从空地开始。

![安澜居建造示例，从左到右为琉璃院、月洞居与徽风院](docs/home.png)

- 按 **B**，用 **1–5** 依次选择房屋、栅栏、花、装饰树和农田。选中房屋时，再按 **1** 或再次点第一个按钮，在琉璃院、月洞居、徽风院之间切换。三种房屋都需要连续 **9 × 5** 格空地，旧存档的房屋默认使用琉璃院。
- 再按 **B** 退出建造，点击农田或靠近按 **F**。播种花费 8 能量币，完成一次旷野探索或赢得竞技场后成熟，每块田收获一枚潮露果。顶部「农田管理」支持批量处理。有作物的田须先收获再移除。
- 皇城、旷野和家园共享昼夜与天气。约 16 分钟走完一昼夜。雨后低洼处有积水，河水随潮汐涨落，夜晚能看到宫灯和星空倒影，雪停后积雪逐渐融化。单人可在皇城按 **M → 天时** 查看预报并等到指定时段，休息不会催熟作物。

## 局域网联机

所有玩家使用同一版本，协议为 **`WhaleRealm/12`**。一个房间最多 4 人，含房主。

1. 房主在皇城按 **Esc → 局域网联机**，填写昵称并创建房间。默认游戏端口为 UDP 24870，自动发现使用 UDP 24871。
2. 队员在同一菜单选择附近的房间，也可手动填写房主的局域网 IPv4 地址和端口。找不到房间时，检查网卡、局域网设备互访权限和防火墙。
3. 房主和队员可分别进入皇城、精灵花园或旷野。房间使用房主的世界种子和时钟。进入同一地图后共享标记、掉落与探索进度，捕捉到的精灵归投球者。队员离房后恢复各自的世界种子和时间。
4. **Enter** 打开聊天，回车发送，Esc 取消。消息全房间可见，每条最多 80 字，保留最近 60 条。切图保留，离房清空。

联机时聊天和菜单不会暂停战斗。野外可换装，换宠和技能加点需回城。只要同图还有队友站立，倒下者会在 8 秒后恢复一半生命。全员倒下时仅该地图的队员回城。**安澜居和演武场目前为单人区域**，请先离开房间。

## 开发交接

这次更新替换了世界绘制、角色材质、音效库和野外地图系统。与此前的 [`main` 提交 eb08cca](https://github.com/wangzhan133/JinyvGameProject/commit/eb08cca85dc7e0ca3acf1f35cfaa5f9b962528aa) 相比，**当前主城采用环城河、双月池和可旋转镜头**。请从最新 `main` 开分支。旧版[框架总览](docs/鲸域-游戏框架总览.md)保留作历史记录，里面的地图名、截图和部分调用关系已经过时。

第一次接手先按 F5，从皇城出城再回城，转动视角，进入家园放置和移除一块农田。这样能同时确认资源导入、入口、镜头切换和鼠标定位。遇到地图只有碰撞、缺少画面的情况，先检查 [project.godot](project.godot) 的自动加载项和 Godot 输出里的首条脚本错误。

本地开发版在等距渲染版本上接入了 [Music](tools/music.gd)。[GameState](tools/game_state.gd) 在实际领到野外奖励时发出 `field_rewarded`，由本机判定是否触发战斗或尾奏。区块卸载和首次同步既有进度不会产生奖励。角色与精灵头像取自 [TideArt](tools/tide_art.gd) 的静止帧，见 [HUD 头像](tools/hud_portrait.gd)。[世界舆图提案](docs/世界舆图提案/) 仅供评审，当前野外入口仍为无尽旷野。

### 主城接手步骤

后续主城改造可以独立进行。建议先保留现有路线做一栋建筑的验证，再批量移动。以下文件按实际修改顺序排列。

| 要改的内容 | 从哪里开始 | 需要一起检查 |
| --- | --- | --- |
| 城区范围、建筑门址、出生位 | [capital.gd](tools/capital.gd) 的 `SIZE`、`SPAWN`、`GATES` | [city.gd](tools/city.gd) 的角色、碰撞和交互提示，[lan/world.gd](tools/lan/world.gd) 的 `CITY_SPAWNS`，以及 [pet.gd](tools/pet.gd) 的跟随 |
| 地基与通道 | `Capital.footprint()`、`base()`、`BLOCKS`、`POOLS` | 当前朱雀门中间留 50 单位通道。房屋、池塘、河岸的阻挡要与显示对齐 |
| 望潮桥与旷野出口 | `Capital.BRIDGE`、`LANDING`、`EXIT` 和 [stone_bridge.gd](tools/pixel/stone_bridge.gd) | 城门只通行。桥面与脚点共用 `rise()`，河水从拱下通过。检查碰撞、前后栏杆、石板声、地图与出城提示 |
| 皇城屋顶、立面和灯位 | [pavilion.gd](tools/pixel/pavilion.gd) → [halls.gd](tools/pixel/halls.gd) → [batches.gd](tools/pixel/batches.gd) | 四个方向、转动中点、门前遮挡、倒影、积雪和夜灯 |
| 精灵花园与寄养 | [花园](tools/garden.gd)、[园路](tools/world/garden.gd)、[名册](tools/garden_book.gd)、[仓库](tools/pc_ui.gd) | 北门和告示、名册分组、同名记录、随身和出战切换、园内跟随、联机收藏隔离 |
| 家园房屋与建造预览 | [cottage.gd](tools/pixel/cottage.gd) → [tide_art.gd](tools/tide_art.gd) → [atlas.gd](tools/pixel/atlas.gd) | 旧存档默认样式，家园图标和预览，摆放与移除后的图像、阴影和灯位 |
| 道路、广场、河岸 | [ground.gd](tools/pixel/ground.gd) 的 `_build_grid()`、`_palace_walls()`、`make_tiles()` | [diamonds](tools/pixel/diamonds.gdshader)、[soil](tools/pixel/soil.gdshader)、[surface](tools/pixel/surface.gdshaderinc) 和 [riverbank](tools/riverbank.gdshader) 共同决定地表和水域 |
| 舆图与功能入口 | `Capital.chart()`、[port_guide.gd](tools/port_guide.gd)、`City._do_action()` | 舆图指北，底图道路有独立绘制坐标。保留 `action` 标识，核对 F 和 M 到达同一功能 |

**坐标要以脚底为准。** 皇城逻辑范围为 1920 × 1536。`GATES[].at` 表示门口的脚底坐标，朱雀门的出城交互已移至 `Capital.EXIT`。脚点减去 `Capital.FEET`，即 `(0, 8)`，可得角色节点坐标。`SPAWN` 已经是玩家节点位置，联机出生偏移直接加在它上面。场景文件只提供入口，实际地面和建筑在运行时生成。修改 `assets/palace/capital.png` 不会改变当前主城。

改完先跑 `capital`、`bridge`、`rooms`、`garden`、`pixel_render` 和三组联机测试。验收时从四个朝向检查 12 个交互点与 4 个出生位，再拉远到 0.385× 看河岸。主城和旷野的默认镜头均为 1×、45°。如果两地人物看起来不同，先比对镜头倍率、朝向、角色脚点和装备，再检查图集。

### 渲染与素材

1. [PixelStage](tools/pixel/stage.gd) 负责等距画面合成。[Lens](tools/pixel/lens.gd) 保存正逆变换。皇城屋架用独立的正交 3D 视口投影成像素图，接入 2D 景物批次。`Upright` 保持角色直立。碰撞、怪物、寻路和网络使用二维世界坐标。新增点击逻辑需把屏幕坐标反投影。
2. 本地场景有三个 640 × 360 离屏视口。`Mirror` 画天空与倒影，`Waves` 画雨滴和脚步波纹，`Terrain` 合成地形和水面。UI 单独缩放。无图形模式和后台联机房间不会建立这套视口，改着色器后务必做图形测试。
3. [Ground.ZONES](tools/pixel/ground.gd) 的顺序对应着色器里的区域编号。雨雪朝向由[降水脚本](tools/pixel/precipitation.gd)控制，落点再换算到世界中。排查水域时把 `PixelStage.debug_layer` 临时设为 `6`，红为水面、绿为石岸、蓝为积水及反光外缘，完成后恢复 `0`。
4. 角色使用 [assets/pixel](assets/pixel/) 的正式图集。改动作同时检查[步态](tools/pixel/stride.gd)、[持械姿势](tools/combat/weapon_pose.gd)、[角色控制](tools/hero.gd)与[锁定](tools/combat/targeting.gd)。步速基准为 128 单位/秒，走跑画格和脚步声要与位移一致。修改攻击前摇时也要校对实际命中时刻、取消和连段衔接。
5. [渲染与素材说明](docs/pixel-rendering.md)列出人物原画烘焙、八向透明静态帧、动作表导出和调试方法。音效由 [build_sound.py](tools/build_sound.py) 离线生成，75 个 WAV 由 [sound_bank.gd](tools/combat/sound_bank.gd) 引用。生成后重新导入并提交对应资源与 `.import`、`.uid`，不要提交 `.godot/`。旧版 `assets/palace`、`assets/tide`、`assets/pixels` 和 `assets/companion_walk` 已从正式导出中排除。

### 地图、存档与联机

| 模块 | 当前约定 | 修改时的风险 |
| --- | --- | --- |
| 旷野 | 入口只有 [wild.tscn](scenes/wild.tscn)。[Land](tools/world/land.gd) 按种子和世界坐标生成地貌，每区块 16 × 16 格，边长 256。旧的 `plain.tscn` 和 `forest.tscn` 已移除 | 改动地形公式会改变旧种子的地貌。保留渡口、负坐标跨块、栖息地、涨潮海岸拦截和临水禁积水检查 |
| 区块 | [wild.gd](tools/world/wild.gd) 在单人或房主端取所有旷野玩家周围 5 × 5 区块的并集。[surface_window.gd](tools/world/surface_window.gd) 为本机提供 9 × 9 区块的环形地表纹理 | 生成精灵和绘制地表各自有范围。卸载区块不能计入击败、奖励或探索进度，客机不能重复生成野怪 |
| 家园 | [Yard](tools/world/yard.gd) 定义 80 × 42 格含围墙的区域，原点 `(0, 48)`，每格 16 单位。可用范围 `gx=1…78`、`gy=1…40`，由原先 760 格扩到 3,120 格 | 保留旧格号。旧房变宽可能覆盖旧田，按原锚点优先选中。新放置才检查完整地基。改动 [home.gd](tools/home.gd) 后检查保存失败的撤销与 `row_changed`，避免删掉物件后留下影子或灯光 |
| 固定镜头 | 安澜居和竞技场各自固定一屏，外围无水。家园地面按 1280 × 720 逻辑范围投影，演员倍率独立，农田每格在画框中为 8 × 8 像素 | 从固定场景回城要恢复原朝向和滚轮档位。不要将固定场景的 `frame_room()` 用到皇城或旷野 |
| 局域网 | [session.gd](tools/lan/session.gd) 管房间、切图和分片，[world.gd](tools/lan/world.gd) 管各地图的玩家与快照，[replicas.gd](tools/lan/replicas.gd) 在客机回放精灵与特效 | 同一进程可能同时运行皇城、花园和后台旷野。按所在地图查找对象，使用 `Lan.members()`。伤害和奖励由房主结算。变更网络数据时同步修改收发端、协议号和联机测试 |

Windows 存档目录为 `%APPDATA%\WhaleRealm\`。替换版本前可备份整个目录，尤其是主存档和备用文件。键位、音量、分辨率和 UI 比例保存在 `controls.json`。

- [GameState](tools/game_state.gd) 的存档版本为 **8**，包含 `world_seed`。旧进度保留精灵、装备、技能和家园格位。早期存档缺少武器字段时沿用木弓，新档默认长枪。旧版缺少种子时，首次成功保存后固定地貌。
- 加载顺序是 `save.json`、`save.json.bak`、`save.json.tmp`。主档和备份都不存在时还会查找旧版目录。发现文件但全部无法读取时会保护原件。本次游戏不会覆盖原存档，先备份，再排查格式和目录权限。
- 新增存档字段应同时检查 `_snapshot()`、`_valid_save()` 和 `_restore()`。联机时房主种子和时间只供房间使用，离房后应恢复玩家自己的本地数据。

### 回归测试

Windows 下建议使用 [tests/run.ps1](tests/run.ps1)。先完成资源导入，把下面的 `$godot` 换成本机 Godot 控制台可执行文件的路径。脚本为每个测试进程隔离存档，日志写入 `build/test-*/`。无参数时会运行全部常规测试，含双人和四人本机联机。发布包另行验证。

```powershell
$godot = 'Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
& ./tests/run.ps1 -Godot $godot
& ./tests/run.ps1 -Godot $godot -Graphics -Suite architecture,bridge,capital,garden,rooms,yard,pixel_render,watershed
& ./tests/run.ps1 -Godot $godot -Graphics -Suite lan,lan_groups
```

| 改动 | 建议优先执行的测试 |
| --- | --- |
| 入口、家园、相机 | `architecture`、`bridge`、`capital`、`garden`、`rooms`、`yard`、`display`、`controls` |
| 水岸、雪雨、声音 | `riverbank`、`watershed`、`weather`、`pixel_render`、`sound`、`music` |
| 头像与状态栏 | `hud`、`companion_walk`、`trial` |
| 角色、战斗和养成 | `traveler`、`handling`、`weapons`、`strikes`、`player_skills`、`combat`、`trial`、`adventure` |
| 伙伴与跨图同步 | `companion_walk`、`pet_styles`、`lan`、`lan_groups` |

需要单项排查时，可在仓库根目录直接运行 `godot --headless --path . --script res://tests/check_capital.gd`。实际回读渲染缓冲时请去掉 `--headless`。手动启动联机测试时，每个角色各用一个进程，房主先启动。双人用 `check_lan.gd` 加 `-- host 24980`、`-- guest 24980`，花园双人用 `check_lan_garden.gd` 加 `-- host 24982`、`-- guest 24982`，四人用 `check_lan_groups.gd` 加 `-- host 24981`、`-- east 24981`、`-- west 24981`、`-- north 24981`。这些测试连接本机回环地址。交付前如有多台设备，再实测房间发现、手动加入和不同网卡下的连接。

### Windows 导出

安装与 Godot 版本匹配的 Windows 导出模板，使用仓库的 [Windows Desktop 预设](export_presets.cfg)。在仓库根目录执行以下 PowerShell 命令，沿用上面的 `$godot`。验证时工作目录指向构建目录，从包外指定 [check_release.gd](tests/check_release.gd)，以便暴露开发目录掩盖的漏打包问题。

```powershell
$dir = New-Item -ItemType Directory -Force -Path 'build/WhaleRealm-Pixel'
$app = Join-Path $dir.FullName 'WhaleRealm.exe'
$check = (Resolve-Path -LiteralPath 'tests/check_release.gd').Path
& $godot --headless --path . --export-release 'Windows Desktop' $app
if ($LASTEXITCODE -ne 0) { throw '导出失败' }
& $godot --path $dir.FullName --main-pack $app --script $check
if ($LASTEXITCODE -ne 0) { throw '发布包检查失败' }
```

`build/` 由 Git 忽略。分发时使用导出的程序，仓库保留源码、运行资源、测试与文档。
