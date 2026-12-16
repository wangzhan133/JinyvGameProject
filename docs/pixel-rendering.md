# 鲸域的 2D 等距像素渲染

旋转视角时，地图上的河道会转到屏幕另一侧，旅人却始终直立，脚下的涟漪也留在原地。实现这个效果的关键是分开处理**世界坐标、投影后的脚点和脚点上的像素画**。碰撞、寻路、栖息地和联机同步仍使用原来的二维地图坐标。

下文按五段参考视频的主题说明《鲸域》的实现。项目使用 Godot 原生 2D 节点、GDScript 和 `canvas_item` 着色器，没有引入 3D 场景或外部渲染引擎。各节所列参数与算法以本仓库为准。

## 一帧如何组成

[PixelStage](../tools/pixel/stage.gd) 在皇城、旷野、安澜居和竞技场接管当前场景的显示。图形模式下，它为本地画面建立三个 640 × 360 的独立 `SubViewport`，各自关闭 3D，使用单独的 `World2D`。切换场景会释放旧的显示节点。联机后台地图不需要再画一份。

| 层 | 画什么 | 谁读取 |
| --- | --- | --- |
| `Mirror` | 天空、沿脚点上下翻转的景物、角色当前帧与持械姿态 | 水面取倒影 |
| `Waves` | 透明背景上的雨滴和涉水波纹 | 水面取波峰亮度与采样偏移 |
| `Terrain` | 先画地表、皇城菱形图块和投影，再合成对应场景的水面与雨洼 | 主画面底图 |
| 主画面 | 在底图上穿插直立景物和角色，再画降水、日照与灯光，最后映射到统一调色板 | 玩家看到的世界。界面另在 `CanvasLayer` 绘制 |

`--headless` 下仍运行镜头变换和输入换算，但不创建这三个视口。因此逻辑测试能查出旋转后点错目标，不能替代对倒影和波纹的实际画面检查。

## 01 · 等距视角旋转

[镜头](../tools/pixel/lens.gd) 保存一对正逆变换。默认视角下，逻辑地图中向右、向下各走 16 个单位，屏幕位移分别为 `(16, 8)` 和 `(-16, 8)`，一个方格对应 32 × 16 的菱形。按 **Z / X** 左转或右转 90°。转动过程中平滑改变投影基向量，最后将显示位置对齐到像素。

- **地面**　[ground.gd](../tools/pixel/ground.gd) 在皇城用 `MultiMeshInstance2D` 批量绘制菱形图块。旷野按镜头范围读取环形地形贴图。平移只改整批偏移，旋转时重算各格中心。[地表着色器](../tools/pixel/surface.gdshaderinc) 用逆变换把屏幕像素还原为地图采样点，避免草纹、水洼和雪边跟着镜头滑动。
- **角色与遮挡**　`PixelStage.mount()` 让显示部件挂在 `Upright` 下，父节点保留物理位置。镜头只投影脚点，显示部件抵消倾斜和缩放。[batches.gd](../tools/pixel/batches.gd) 按屏幕脚点的纵坐标给景物排序，在角色所在的深度分批绘制。挡住旅人的树冠和门楼只在遮挡处淡出。
- **操作**　[hero.gd](../tools/hero.gd) 将按键方向逆变换回地图，所以按上仍向屏幕上方移动。`PixelStage.aim_point()` 优先检查鼠标是否点中直立的精灵身体，命中时返回精灵的逻辑位置。罗盘红针始终标示舆图的北方。

皇城和旷野共用朝向和 10 档滚轮缩放，范围从 0.385× 到 1.75×，默认 1×。安澜居和竞技场使用 `frame_room()` 固定全景，临时关闭转向、滚轮和震屏，离开后由 `open_field()` 恢复原来的视野。地图和直立物件共用倍率，名字和血条按界面设置显示。名牌挡住旅人或锁定目标时，名字、血条和捕捉率会一起向侧面让开。

相机跟随和角色脚点使用同一份物理插值位置，按窗口实际像素对齐。三个 640 × 360 缓冲只平移整数格，[地形合成](../tools/pixel/present.gdshader)补回余下的屏幕位移，避免斜向走动时背景和人物分别取整。

旅人速度按物理步长逐渐接近目标速度，起步后约 0.25 秒达到基础速度 128 单位/秒，松键后约 0.14 秒刹停。步行每步 30 单位，跑步每步 38.4 单位，动画和脚步声都跟随实际位移。闪避结束清除冲刺速度。[锁定逻辑](../tools/combat/targeting.gd)只改变朝向，后撤时反放循环步幅。锁定时先将目标方向投影到屏幕，再给身体和手持物选择同一个八向画格。临近两种朝向的分界线时，保留少量角度余量，避免频繁切帧。

近战自动起手与接触帧共用武器判定，敌人在前摇中离开仍可躲开。房主按地图分别判定，客机接收目标编号、朝向和步幅。联机协议 `WhaleRealm/10` 同步步速以及房主的世界种子、探索进度、手动瞄准、界面占用状态和同图战斗音效。所有队员需使用同一版客户端。

## 02 · 雨天、积水与脚步

[precipitation.gd](../tools/pixel/precipitation.gd) 在屏幕坐标中沿固定方向绘制雨线，触地时才把落点反投影到地图。干地只溅起水珠，水面会在同一点激起环形波。雪花使用画幅内的局部粒子坐标，角色行走、转向和镜头位移都不会改变雨雪的落向。

入水首步触发飞溅，后续脚步按实际位移触发。站立与传送不会发出脚步声。石砖、草地、土路、落叶、沙地、木板、积雪、雨洼和河水各有三段采样，连续两步会避开相同采样。攻击音在动作接触帧触发。风、树林、水岸和雨声按环境淡入淡出，音量为零时会停止播放。房主负责同图战斗音效，客机按自身与声源的距离混音。

[音效生成器](../tools/build_sound.py) 离线制作 75 个 44.1 kHz WAV。其中 27 个脚步音效由 [CC0 录音](鲸域-地形脚步.md) 混制，其余音效采用固定噪声种子合成。安装 NumPy 后执行 `python tools/build_sound.py --footsteps-only` 单独重建脚步，去掉参数重建全部音效。运行 `godot --headless --path . --import` 更新导入缓存。游戏运行时直接加载[音效表](../tools/combat/sound_bank.gd)。

天空使用相对画面中心的远景坐标，云影以地面世界坐标采样。两者的水平漂移由 [Weather.drift_at](../tools/weather.gd) 对风速积分得出。阵风只改变当前速度，长时间游玩、斜走或暂停恢复都不会重算已经走过的距离。

[wave.gdshader](../tools/pixel/wave.gdshader) 把波峰强度写入 `Waves` 的红色通道，把两个方向的扰动写入绿色和蓝色通道。[水面着色器](../tools/riverbank.gdshader) 用相同的像素偏移采样水底和倒影。雨越大，洼地成水的阈值越低，反光的范围就越大。水洼位置来自固定的地形噪声，不随雨滴随机移动。

## 03 · 无尽旷野、水位与河岸

![雨后木桥和深水河道](shore.png)

[land.gd](../tools/world/land.gd) 用存档里的 `world_seed` 和世界坐标计算大陆、河道、湿度与温度。平原、沙滩、海洋、沙漠、丛林和森林共用一片连续地形。出城附近保留草地、渡口与一条固定过桥的支流，向远处逐渐混入随机河网。灯水母限于内河，沙蟹限于沙滩，普通精灵和追猎都按同一组栖息地规则选点。

- [wild.gd](../tools/world/wild.gd) 每 16 × 16 格划为一个区块，每格宽 16 世界单位。主机为每位野外玩家保留周围 5 × 5 区块的并集。区块卸载不结算掉落，离开出生区块但仍在玩家附近的精灵会继续活动。最后一人离开旷野时清空本轮遇敌进度。
- [surface_window.gd](../tools/world/surface_window.gd) 用 9 × 9 个槽位循环保存周边地形。每 8 个世界单位采样一次岸高、湿度、温度和河道标记，换区时仅填充新增页。槽位可以复用，地形取样始终使用真实世界坐标。负坐标向下取整。超远距离受引擎浮点坐标精度限制。
- [riverbank.gdshader](../tools/riverbank.gdshader) 用岸高梯度分辨近岸与远岸，按相机朝向绘制岩石顶面、暗色断面和水线泡沫。越接近河心，蓝色越深，越少透出河床。角色入水时按脚下深度遮住靴子，并将倒影上移到水线。海岸以沙滩过渡到海浪。
- [SkyClock.waterline()](../tools/sky_clock.gd) 将每日两次潮汐叠加当前和 50 个游戏分钟前的降雨强度。海岸碰撞预留最高潮位和岸线扰动。步行、斜向滑行和闪避按脚底碰撞范围逐段检查，每段最长 1.5 个世界单位。内河和桥面保持可通行，河口以海域限制为准。
- [surface.gdshaderinc](../tools/pixel/surface.gdshaderinc) 与 [ground.gd](../tools/pixel/ground.gd) 共同排除低岸、桥头和临水的雨洼候选点。在斜坡和窄河湾，额外检查八个方向的岸高。雨洼的反光边、落雨波纹和脚步采样也避开这段干地。

## 04 · 夜空倒影与灯火

[firmament.gdshader](../tools/pixel/firmament.gdshader) 为 `Mirror` 画天空：白天是随风移动的云，夜里叠加两层不同密度的星点和沿弯曲光带累积的极光。随后绘制景物和角色的倒置副本。它们和正面画面共用脚点、纹理与动作，水面只在河流和水洼中显出这份镜像。水深和夜色会改变反射比例，波纹则局部打散倒影。

[sky_light.gdshader](../tools/sky_light.gdshader) 在世界画面合成后加入云影、晨昏色温、夜色和局部灯光，并保留星光、灯芯和极光的亮度。最后通过 `assets/pixel/tidelight.png` 将世界画面映射到 256 色。调色板改动后，用 [build_pixel_palette.gd](../tools/build_pixel_palette.gd) 重建这张查找表。运行时无需逐像素遍历整套颜色。

## 05 · 飘雪、积雪与消融

飘雪与积雪是两个独立的量。[天气系统](../tools/weather.gd) 依据游戏分钟计算 `snow` 和 `cover`。前者控制空中的 `GPUParticles2D`，从 3 × 3 排列的九种雪花中取样，随风飘落并在寿命两端淡入淡出。后者变化更慢，所以停雪后地面不会突然恢复原色。

- [soil.gdshader](../tools/pixel/soil.gdshader) 依据世界坐标的积雪遮罩替换地表纹理，铺装与桥面仍能透出底色。
- [atlas.gd](../tools/pixel/atlas.gd) 为景物缓存原色和覆雪两套图集。[Brush.winter()](../tools/pixel/brush.gd) 按朝上的边缘与亮度变化找出屋脊和枝梢。[sprite.gdshader](../tools/pixel/sprite.gdshader) 依据积雪量逐片切换颜色。倒影使用相同的覆雪状态。

降雨、积雪和水位都能由游戏时间直接重建。读档、在皇城休息或加入联机房间时，不需要重放之前的每一场雨雪。联机同步房主的游戏时间，不同步每一滴雨。

## 06 · 叶簇行波和建筑比例

[canopy.gd](../tools/pixel/canopy.gd) 分开绘制树干、枝杈和叶簇。[sprite.gdshader](../tools/pixel/sprite.gdshader) 以每秒 16 次的节拍沿树冠传播相位差。小风使叶簇移动约一个原画像素，阵风会加大偏移。树根和碰撞位置保持不动，树影和倒影沿用相同的偏移。低矮草丛和树木按群系分别抽样，出生区、桥头与主路留白。

[皇城布局](../tools/capital.gd) 使用 1920 × 1280 的逻辑区域，交互、建筑、碰撞和舆图都由同一组门址生成。广场连接西市和东坊。四周保留环城河，东西两处月池由 `Capital.POOLS` 定义。河面、石道和池边使用[地形采样](../tools/pixel/ground.gd)与[地表着色器](../tools/pixel/soil.gdshader)共同生成。立面的遮挡深度取台基前沿与角色横坐标相交的位置。

## 07 · 安澜居与演武场的固定镜头

两处场景都把边界对齐 640 × 360 画框，用[院墙与石台](../tools/pixel/courtyard.gd)收边。[镜头](../tools/pixel/lens.gd)分别设置地面的二维变换和直立素材的等比倍率。安澜居把 1280 × 720 的逻辑区域缩放为一屏，人物倍率 0.4375，竞技场按 640 × 360 布局，人物倍率 0.6875。这两处的外围水面均关闭。

[安澜居](../tools/home.gd)北侧预留 48 个世界单位放工具栏。地块原点、16 单位格距、围墙和可用矩形都取自 [Yard](../tools/world/yard.gd)。世界坐标通过 `cell_at()` 和 `center()` 换算，画框里每块农田占 8 × 8 像素。旧档保留格号与作物进度，只有新建的[琉璃院](../tools/pixel/cottage.gd)需要完整的 9 × 5 格空地。

[景物批处理](../tools/pixel/batches.gd)按行缓存正面、倒影、阴影。放置、删除和作物状态变化时，由 `row_changed` 标记要重绘的行。房屋台基前沿比锚点低 18 个画框像素，单独排序。走动时只更新角色深度、鼠标格与遮挡着色器。最后一件建筑移除时，三层实例数和对应灯位必须一起清零。

## 旅人素材与导出

新旅人以用户提供的像素角色动画视频为参考。斜前和侧身按原片像素网格重绘，其余方向补绘，再用左右镜像组成八向。新档默认装备双月长枪，木弓、潮汐短剑和徒手仍可切换。[步态](../tools/pixel/stride.gd) 与[持械动作](../tools/combat/weapon_pose.gd) 共用画格和握点。

![双月长枪八向站姿](traveler.png)

角色原画站高约 80 像素，默认倍率下逐像素显示。斜跑时披风沿肩部和下摆依次闭合，避免衣角在交叉多边形中缺失。[角色着色器](../tools/pixel/traveler.gdshader)在日照前拉开深色衣料的明暗层次，最终合成按窗口分辨率采样人物和武器。`motion.png` 按原片的步行、呼吸、起步、收步、起跑、跑步、急停、转向、受击、倒地顺序记录 65 个姿态。方向补绘用[头部原画](../tools/pixel/artwork/faces.gd)和[关节表](../tools/pixel/landmarks.gd)。双月长枪的宽幅攻击分为 `lance_body.png` 和 `lance_flash.png`，使枪光能随瞄准方向旋转而人物不随之倾斜。联机时各自的相机决定使用哪个朝向。

先导入项目资源。只有修改了原画或动作数据时，才需要重建正式图集。重建后再次导入，再运行导出器和预览。

```sh
godot --headless --path . --script res://tools/build_traveler.gd
godot --headless --path . --import
godot --path . --script res://tools/build_traveler_frames.gd
godot --path . --script res://tools/traveler_demo.gd
```

第一条命令生成正式角色图集 `assets/pixel/traveler.png`。第三条需要图形环境，在 `build/WhaleRealm-Pixel/traveler/` 导出可单独使用的透明素材。`standing/` 下是四种装备状态各八向的 **32 张静态帧**，各装备目录中共有 **64 张动作表**。按 `frames.json` 中的方向列、脚点和逐帧时长读取。`contact_ms` 是命中时刻，`link_frame` 是长枪下一段可衔接的位置。松键时继续播放本段收势。第四条会输出八向预览图，追加 `-- --frames` 可生成 30 帧/秒的预览序列，目录由 `TRAVELER_PREVIEW_DIR` 指定。

## 验证与排查

在仓库根目录运行以下命令。前两条检查角色画格、步态与握点，以及镜头、地表、天气和交互。第三条在图形模式下额外回读三个视口，检查实际的镜像、波峰、积雪与水面变化。

```sh
godot --headless --path . --script res://tests/check_traveler.gd
godot --headless --path . --script res://tests/check_pixel_render.gd
godot --path . --script res://tests/check_pixel_render.gd
godot --path . --script res://tests/check_watershed.gd
godot --path . --script res://tests/check_watershed.gd -- --estuaries
godot --path . --script res://tests/check_sound.gd
godot --path . --script res://tests/check_rooms.gd
godot --path . --script res://tests/check_yard.gd
```

要复查各阶段的画面，在运行中的 `PixelStage` 上切换 `debug_layer`。`0` 最终画面，`1` 地形高度、高光和雨洼，`2` 天空与倒影，`3` 波纹，`4` 照明，`5` 调色前的画面，`6` 水域分色。分色模式下红色是水面，绿色是石岸，蓝色是积水和反光外缘。`check_watershed` 在不同朝向、缩放和水位下回读分色图检查最小间隔。例如，涉水时没有涟漪，先看 `3` 是否出现圆环。如果出现，再看 `1` 的水岸阈值与雨洼遮罩。

也可以在图形模式下运行 `godot --path . --script res://tools/pixel_demo.gd`，把各场景的关键帧保存到 `user://pixel_preview/`。设置环境变量 `PIXEL_PREVIEW_DIR` 可改为其他输出目录。

运行 `godot --headless --path . --script res://tests/check_handling.gd` 可检查加减速、锁定、转向、连段和捕捉保护。若要复现移动和战斗演示，先准备好空的输出目录，再运行下面的命令。[演示脚本](../tools/handling_demo.gd)固定敌人的起始位置并暂停其主动追击，只注入移动键与滚轮输入。Godot 会输出连续的 PNG 和同名 WAV，片长约 18 秒。

```sh
godot --path . --fixed-fps 60 --write-movie build/shot.png --script res://tools/handling_demo.gd
```
