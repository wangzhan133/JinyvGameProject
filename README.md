# 鲸域

《鲸域》是一款用 Godot 4.7 和 GDScript 开发的 2D 俯视像素 RPG。你从鲸落港出发，带着精灵探索平原与树林。在即时战斗中，你可以和伙伴合力击败对手，也可以让伙伴留手，趁捕捉率升高时投球收服它。

![鲸域精灵战斗演示](docs/精灵战斗风格-演示.gif)

## 运行项目

1. 安装 Godot 4.7.x，项目开发使用 4.7.2。
2. 在 Godot 项目管理器中导入仓库根目录的 [project.godot](project.godot)，等待首次资源导入完成。
3. 按 F5 运行项目，从[鲸落港](scenes/city.tscn)开始冒险。

如果已将 Godot 加入 PATH，也可以在仓库根目录执行 `godot --path .`。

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
| [assets/](assets/) · [data/](data/) | 游戏资源与数据 |

项目采用 640 × 360 的内部视口，默认窗口为 1280 × 720，使用整数缩放和 GL Compatibility 渲染器。

## 回归测试

首次导入资源后，在仓库根目录分别运行以下命令，依次检查冒险流程、战斗、操作设置和精灵战斗风格。

```sh
godot --headless --path . --script res://tests/check_adventure.gd
godot --headless --path . --script res://tests/check_combat.gd
godot --headless --path . --script res://tests/check_controls.gd
godot --headless --path . --script res://tests/check_pet_styles.gd
```

## 设计文档

- [游戏框架总览](docs/鲸域-游戏框架总览.md)
- [战斗模式设计](docs/战斗模式设计-v1.md)
- [精灵战斗风格设计](docs/精灵战斗风格设计-v1.md)
- [暂停菜单与改键实现记录](docs/暂停菜单与改键-落地记录.md)
