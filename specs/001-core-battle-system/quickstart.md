# 快速开始: 核心战斗系统

**功能**: 001-core-battle-system
**日期**: 2026-03-23

---

## 前提条件

- Godot Engine 4.x 已安装（推荐 4.3+）
- Git 已安装
- GUT 插件（Godot Unit Test，通过 Godot Asset Library 安装）

## 获取代码

```bash
git clone <repo-url>
cd octopath-like-rpg-demo
git checkout 001-core-battle-system
```

## 打开项目

1. 启动 Godot Editor
2. 点击 "Import" → 选择仓库根目录下的 `project.godot`
3. 等待导入完成

## 安装 GUT 测试框架

1. 在 Godot Editor 中：AssetLib → 搜索 "GUT" → Download & Install
2. 或手动将 `addons/gut/` 目录复制到项目中
3. Project → Project Settings → Plugins → 启用 GUT

## 运行战斗 Demo

1. 在 Godot Editor 中打开 `scenes/battle_scene.tscn`
2. 按 F5（或点击播放按钮）运行场景
3. 战斗自动初始化，前排角色进入待命状态
4. 使用指令菜单选择：攻击 / 技能 / BP 强化 / 交换 / 防御
5. 观察战斗日志面板中的伤害计算详情

## 运行测试

在 Godot Editor 中：
1. 打开 GUT 面板（底部面板 → GUT）
2. 点击 "Run All" 执行全部测试
3. 或指定运行 `tests/` 目录下的特定测试脚本

## 修改战斗数据

所有战斗参数位于 `data/` 目录：

| 文件 | 内容 |
|------|------|
| `data/characters.json` | 角色属性（HP、攻防、武器、元素） |
| `data/enemies.json` | 敌人属性、弱点列表、盾值 |
| `data/skills.json` | 技能参数（倍率、消耗、Boost 效果） |
| `data/status_effects.json` | Buff/Debuff 定义与叠加上限 |
| `data/battle_config.json` | 全局配置（BP 上限、Break 倍率等） |

修改 JSON 文件后重新运行即可验证变更，无需修改代码。

## 验证伤害计算

战斗日志面板会输出每次攻击的完整计算链路：

```
[DamageCalc] 剑士 → 史莱姆:
  base_damage = (180 × 1.5) - (50 × 0.5) = 245.0
  buff_multiplier = 1.30 (p_atk_up: +0.30)
  debuff_multiplier = 1.15 (p_def_down: +0.15)
  break_multiplier = 1.50
  random_factor = 1.02
  final_per_hit = 561
  hit_count = 1
  total_damage = 561
```

核对此日志与 `data/` 中的数据定义，即可验证公式正确性。

## 项目结构速查

```
data/           → 战斗数据 JSON 文件
scripts/
  battle/       → 战斗流程控制（BattleManager）
  actors/       → 角色/敌人数据类
  systems/      → 子系统（弱点/BP/Buff/伤害计算）
  data/         → JSON 数据加载器
  ui/           → 战斗 UI
scenes/         → Godot 场景文件
tests/          → GUT 测试脚本
```
