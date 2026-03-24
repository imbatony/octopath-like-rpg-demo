# 实施计划: 核心战斗系统

**分支**: `001-core-battle-system` | **日期**: 2026-03-23 | **规范**: [spec.md](spec.md)
**输入**: 来自 `/specs/001-core-battle-system/spec.md` 的功能规范

## 摘要

实现《歧路旅人：大陆的霸者》核心战斗机制的 2D 回合制 RPG Demo。基于 Godot 4.x + GDScript，采用 6 个解耦子系统（BattleManager、Actor、WeaknessSystem、BPSystem、BuffDebuffSystem、DamageCalculator）构建。所有战斗规则数据驱动（JSON），伤害计算全链路可追溯。覆盖弱点击破、BP 资源管理、前后排交替和 Buff/Debuff 叠加四大核心机制。

## 技术背景

**语言/版本**: GDScript (Godot 4.x)
**主要依赖**: Godot Engine 4.x 内置框架（Node、Resource、Signal 系统）
**存储**: JSON 文件（角色数据、敌人数据、技能定义、Buff/Debuff 定义）
**测试**: GUT (Godot Unit Test) 或 GDScript 内置断言 + 战斗日志人工校验
**目标平台**: 桌面端（Windows/macOS/Linux，用于开发验证）
**项目类型**: 2D 游戏 Demo（单场景战斗原型）
**性能目标**: 流畅回合处理，无明显卡顿（非实时性能敏感）
**约束条件**: 仅用于机制验证，不追求画面品质；占位符素材
**规模/范围**: 1 个战斗场景，8 名角色上限，3-5 种敌人，10-15 个技能

## 章程检查

*门控: 必须在阶段 0 研究前通过. 阶段 1 设计后重新检查.*

| 原则 | 状态 | 验证说明 |
|------|------|----------|
| I. 机制忠实 | ✅ 通过 | 规范明确要求遵循公开 Wiki 机制规则（FR-001~FR-007），不简化不发明。假设章节记录了合理默认值来源。 |
| II. 数据驱动 | ✅ 通过 | FR-028 强制要求所有角色属性、敌人数据、技能参数、Buff/Debuff 定义通过 JSON 配置，禁止硬编码。技术方案采用 JSON 数据文件。 |
| III. 职责分离 | ✅ 通过 | 技术方案明确划分 6 个解耦子系统：BattleManager（战斗流程）、DamageCalculator（数值计算）、BuffDebuffSystem（状态管理）、WeaknessSystem、BPSystem、Actor。符合三大模块职责边界。 |
| IV. 可解释可验证 | ✅ 通过 | FR-029 要求伤害计算全链路日志输出，FR-030 要求关键事件可追溯。SC-006 定义了日志追溯的可衡量标准。 |
| V. 学习验证范围 | ✅ 通过 | 假设章节明确排除道具、逃跑、召唤等扩展机制。仅验证核心战斗机制，使用占位符素材。 |

**关卡结果**: ✅ 全部通过，无违规。可进入阶段 0。

### 设计后重新检查（阶段 1 完成后）

| 原则 | 状态 | 阶段 1 验证说明 |
|------|------|-----------------|
| I. 机制忠实 | ✅ 通过 | research.md 详细记录各机制 Wiki 来源与决策依据。不确定数值（Break 倍率、防御系数）标注置信度并设为可配置。 |
| II. 数据驱动 | ✅ 通过 | data-model.md 定义 5 个 JSON schema，无硬编码数值。所有参数可通过 JSON 修改。 |
| III. 职责分离 | ✅ 通过 | contracts/system-interfaces.md 定义 7 个独立子系统接口，通过信号解耦。三大模块职责清晰。 |
| IV. 可解释可验证 | ✅ 通过 | DamageCalculator 接口合同定义 log 字段含完整乘区链路。GUT 框架用于自动化验证。 |
| V. 学习验证范围 | ✅ 通过 | 设计范围限于 1 个战斗场景，有限角色/敌人/技能，不涉及扩展机制。 |

**阶段 1 关卡结果**: ✅ 全部通过。无新增违规。

## 项目结构

### 文档(此功能)

```
specs/001-core-battle-system/
├── plan.md              # 此文件
├── research.md          # 阶段 0 输出
├── data-model.md        # 阶段 1 输出
├── quickstart.md        # 阶段 1 输出
├── contracts/           # 阶段 1 输出
└── tasks.md             # 阶段 2 输出 (/speckit.tasks 命令)
```

### 源代码(仓库根目录)

```
project.godot                  # Godot 项目配置
data/
├── characters.json            # 角色属性定义
├── enemies.json               # 敌人属性与弱点定义
├── skills.json                # 技能参数定义
└── status_effects.json        # Buff/Debuff 效果定义

scripts/
├── battle/
│   ├── battle_manager.gd      # 回合流程控制（战斗流程模块）
│   ├── action_queue.gd        # 行动顺序管理
│   └── battle_ai.gd           # 敌方 AI 行动选择
├── actors/
│   ├── actor.gd               # 角色/敌人基类
│   ├── player_actor.gd        # 玩家角色扩展
│   └── enemy_actor.gd         # 敌方单位扩展
├── systems/
│   ├── weakness_system.gd     # 弱点与击破系统
│   ├── bp_system.gd           # BP 管理系统
│   ├── buff_debuff_system.gd  # Buff/Debuff 状态管理（状态管理模块）
│   └── damage_calculator.gd   # 伤害计算引擎（数值计算模块）
├── data/
│   └── data_loader.gd         # JSON 数据加载与校验
└── ui/
    ├── battle_ui.gd            # 战斗界面主控
    ├── command_menu.gd         # 指令选择菜单
    ├── status_panel.gd         # 角色状态面板
    └── battle_log.gd           # 战斗日志输出

scenes/
├── battle_scene.tscn          # 战斗主场景
├── actor_display.tscn         # 角色/敌人显示节点
└── ui/
    └── battle_ui.tscn          # 战斗 UI 场景

tests/
└── test_battle.gd             # 战斗逻辑验证脚本
```

**结构决策**: 采用 Godot 标准项目布局。`scripts/` 下按职责分为 `battle/`（战斗流程）、`systems/`（子系统）、`actors/`（参战单位）、`data/`（数据加载）、`ui/`（界面），与章程要求的三大模块职责分离对应。数据文件集中在 `data/` 目录。

## 复杂度跟踪

> 章程检查无违规，无需证明。
