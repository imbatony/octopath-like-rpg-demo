# 数据模型: 核心战斗系统

**功能**: 001-core-battle-system
**日期**: 2026-03-23
**来源**: [spec.md](spec.md)、[research.md](research.md)

---

## 实体关系概览

```
BattleState 1──* Actor (玩家角色 / 敌人)
BattleState 1──1 ActionQueue
Actor 1──* StatusEffect (Buff/Debuff)
Actor *──* Skill (通过数据引用)
Enemy(Actor) 1──1 WeaknessInfo
```

---

## 实体定义

### 1. Actor（参战单位基类）

角色和敌人的共同基类。

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `id` | String | ✅ | 唯一标识符 |
| `name` | String | ✅ | 显示名称 |
| `max_hp` | int | ✅ | 最大生命值 |
| `current_hp` | int | ✅ | 当前生命值 |
| `max_sp` | int | ✅ | 最大技能点 |
| `current_sp` | int | ✅ | 当前技能点 |
| `p_atk` | int | ✅ | 物理攻击力 |
| `p_def` | int | ✅ | 物理防御力 |
| `e_atk` | int | ✅ | 属性攻击力 |
| `e_def` | int | ✅ | 属性防御力 |
| `speed` | int | ✅ | 速度（决定行动顺序） |
| `grade` | int | ✅ | 品级（用于 Grade 补正计算） |
| `is_alive` | bool | — | 派生属性：`current_hp > 0` |
| `status_effects` | StatusEffect[] | — | 当前所有活跃 Buff/Debuff |

### 2. PlayerCharacter（玩家角色，继承 Actor）

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `bp` | int | ✅ | 当前 BP 数量（初始 1，上限 5） |
| `bp_consumed_this_turn` | bool | — | 本回合是否消耗了 BP |
| `row` | String | ✅ | 所属排位："front" 或 "back" |
| `weapon_type` | String | ✅ | 武器类型（剑/枪/短剑/斧/弓/杖） |
| `element` | String | ✅ | 擅长元素（火/冰/雷/风/光/暗） |
| `skill_ids` | String[] | ✅ | 可用技能 ID 列表（引用 Skill 数据） |

**验证规则**:
- `bp` 范围：0 ≤ bp ≤ 5
- `row` 枚举：仅允许 "front" 或 "back"
- `weapon_type` 枚举：剑、枪、短剑、斧、弓、杖
- `element` 枚举：火、冰、雷、风、光、暗

### 3. Enemy（敌人，继承 Actor）

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `weaknesses` | String[] | ✅ | 弱点属性列表（从 12 种属性中选取） |
| `max_shield` | int | ✅ | 最大弱点护盾层数 |
| `current_shield` | int | ✅ | 当前弱点护盾层数 |
| `is_broken` | bool | — | 是否处于 Break 状态 |
| `break_duration` | int | ✅ | Break 持续回合数（数据定义） |
| `break_remaining_turns` | int | — | Break 剩余回合数 |
| `revealed_weaknesses` | String[] | — | 已被揭示的弱点列表 |
| `skill_ids` | String[] | ✅ | 可用技能 ID 列表 |

**验证规则**:
- `weaknesses` 元素必须属于 12 种有效属性
- `max_shield` ≥ 1
- `current_shield` 范围：0 ≤ current_shield ≤ max_shield
- `break_duration` ≥ 1
- `revealed_weaknesses` 是 `weaknesses` 的子集

**状态转换**:

```
Normal ──[shield 降至 0]──> Broken
Broken ──[经过 break_duration 回合]──> Normal (shield 重置为 max_shield)
```

### 4. Skill（技能）

技能数据由 JSON 定义，运行时为只读数据。

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `id` | String | ✅ | 唯一标识符 |
| `name` | String | ✅ | 显示名称 |
| `damage_type` | String | ✅ | 伤害类型："physical" 或 "elemental" |
| `attribute` | String | ✅ | 攻击属性（12 种之一：剑/枪/短剑/斧/弓/杖/火/冰/雷/风/光/暗） |
| `power` | float | ✅ | 基础威力倍率（乘在基础伤害之后） |
| `sp_cost` | int | ✅ | SP 消耗量 |
| `hit_count` | int | ✅ | 基础攻击段数（默认 1） |
| `target_type` | String | ✅ | 目标类型：“single”、“all_enemies”、“single_ally”、“all_allies” |
| `boost_type` | String | ✅ | BP 强化类型：“hit_count”（增加段数）或 “power”（增加倍率） |
| `boost_modifier` | float | ✅ | BP Boost 系数（0.8~1.0），用于公式 `1 + boost_modifier × boost_level` |
| `status_effects` | SkillEffect[] | — | 附带的 Buff/Debuff 效果（可选） |

**SkillEffect（技能附带效果）**:

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `effect_type` | String | ✅ | 效果类别（如 "p_atk_up"、"p_def_down"） |
| `value` | float | ✅ | 数值百分比（如 0.15 = 15%） |
| `duration` | int | ✅ | 持续回合数 |
| `target` | String | ✅ | 作用目标："self"、"target"、"all_allies"、"all_enemies" |

**验证规则**:
- `damage_type` 枚举：physical、elemental
- `attribute` 必须属于 12 种有效属性
- `power` > 0
- `sp_cost` ≥ 0
- `hit_count` ≥ 1
- `boost_modifier` 范围：0.0 ~ 1.0
- `boost_type` 枚举：hit_count、power

### 5. StatusEffect（状态效果实例）

挂载在 Actor 上的活跃 Buff/Debuff 实例。

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `effect_type` | String | ✅ | 效果类别标识（如 "p_atk_up"、"p_def_down"、"e_atk_up"） |
| `category` | String | ✅ | 乘区标识："active_buff"、"active_debuff" |
| `value` | float | ✅ | 效果数值（百分比，如 0.15） |
| `remaining_turns` | int | ✅ | 剩余持续回合数 |
| `source_actor_id` | String | ✅ | 来源角色 ID |
| `source_skill_id` | String | ✅ | 来源技能 ID |
| `max_value` | float | ✅ | 该类别效果的叠加上限 |

**效果类别枚举**:

| effect_type | 方向 | 说明 |
|-------------|------|------|
| `p_atk_up` | Buff | 物理攻击力提升 |
| `p_atk_down` | Debuff | 物理攻击力降低 |
| `p_def_up` | Buff | 物理防御力提升 |
| `p_def_down` | Debuff | 物理防御力降低 |
| `e_atk_up` | Buff | 属性攻击力提升 |
| `e_atk_down` | Debuff | 属性攻击力降低 |
| `e_def_up` | Buff | 属性防御力提升 |
| `e_def_down` | Debuff | 属性防御力降低 |
| `speed_up` | Buff | 速度提升 |
| `speed_down` | Debuff | 速度降低 |

**叠加规则**:
- 同 `source_actor_id` + 同 `source_skill_id` → 仅刷新 `remaining_turns`，不改变 `value`
- 不同来源的同 `effect_type` → 加法叠加 `value`（累加至 `max_value` 上限）
- 每回合结束时 `remaining_turns -= 1`，降至 0 时移除

### 6. BattleState（战斗状态）

一场战斗的全局状态容器。

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `turn_number` | int | ✅ | 当前回合数（从 1 开始） |
| `phase` | String | ✅ | 当前战斗阶段（枚举）|
| `player_party` | PlayerCharacter[] | ✅ | 玩家队伍（最多 8 人） |
| `enemy_party` | Enemy[] | ✅ | 敌方编队 |
| `action_queue` | ActionEntry[] | — | 当前回合行动顺序队列 |
| `result` | String | — | 战斗结果："ongoing"、"victory"、"defeat" |

**phase 枚举**: `BATTLE_START`、`TURN_START`、`PLAYER_COMMAND`、`EXECUTE_ACTIONS`、`TURN_END`、`CHECK_RESULT`、`BATTLE_END`

### 7. ActionEntry（行动队列条目）

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `actor` | Actor | ✅ | 行动者引用 |
| `action_type` | String | ✅ | 行动类型："attack"、"skill"、"defend"、"swap" |
| `target` | Actor / Actor[] | — | 行动目标 |
| `skill_id` | String | — | 使用的技能 ID（action_type 为 skill 时） |
| `bp_consumed` | int | — | 本次消耗的 BP 数量（0~3） |
| `swap_target` | Actor | — | 交换目标（action_type 为 swap 时） |

---

## 配置数据（BattleConfig）

全局战斗配置参数，由 `data/battle_config.json` 定义。

| 字段 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| `bp_initial` | int | 1 | 战斗开始时的初始 BP |
| `bp_max` | int | 5 | BP 上限 |
| `bp_regen` | int | 1 | 每回合 BP 自然恢复量 |
| `bp_boost_max` | int | 3 | 单次行动最大 BP 消耗 |
| `weakness_multiplier` | float | 2.5 | 弱点命中伤害倍率 |
| `break_damage_multiplier` | float | 2.0 | Break 状态伤害倍率 |
| `min_damage_threshold` | int | 10 | 低于此值时伤害改为随机 1~10 |
| `random_variance_min` | float | 0.98 | 随机波动下限 |
| `random_variance_max` | float | 1.02 | 随机波动上限 |
| `crit_rate_base` | float | 0.05 | 基础暴击率 |
| `crit_damage_multiplier` | float | 1.25 | 暴击伤害倍率 |
| `back_row_sp_regen_rate` | float | 0.10 | 后排每回合 SP 恢复比例 |
| `back_row_hp_regen_rate` | float | 0.10 | 后排每回合 HP 恢复比例 |
| `grade_base_table` | Dictionary | {1: 1.68, 2: 2.0, ...} | Grade 补正基础表 |

---

## JSON 数据文件 Schema

### data/characters.json

```json
[
  {
    "id": "warrior_01",
    "name": "剑士",
    "max_hp": 800,
    "max_sp": 60,
    "p_atk": 180,
    "p_def": 120,
    "e_atk": 80,
    "e_def": 90,
    "speed": 100,
    "weapon_type": "sword",
    "element": "fire",
    "grade": 1,
    "skill_ids": ["slash_single", "flame_strike"]
  }
]
```

### data/enemies.json

```json
[
  {
    "id": "slime_01",
    "name": "史莱姆",
    "max_hp": 500,
    "max_sp": 30,
    "p_atk": 80,
    "p_def": 50,
    "e_atk": 60,
    "e_def": 40,
    "speed": 60,
    "weaknesses": ["sword", "fire", "lightning"],
    "max_shield": 3,
    "break_duration": 1,
    "grade": 1,
    "skill_ids": ["slime_tackle"]
  }
]
```

### data/skills.json

```json
[
  {
    "id": "slash_single",
    "name": "横斩",
    "damage_type": "physical",
    "attribute": "sword",
    "power": 1.5,
    "sp_cost": 8,
    "hit_count": 1,
    "target_type": "single",
    "boost_type": "power",
    "boost_modifier": 0.8,
    "status_effects": []
  },
  {
    "id": "defense_down_strike",
    "name": "破甲斩",
    "damage_type": "physical",
    "attribute": "sword",
    "power": 1.2,
    "sp_cost": 12,
    "hit_count": 1,
    "target_type": "single",
    "boost_type": "power",
    "boost_modifier": 0.8,
    "status_effects": [
      {
        "effect_type": "p_def_down",
        "value": 0.15,
        "duration": 3,
        "target": "target"
      }
    ]
  }
]
```

### data/status_effects.json

```json
{
  "effect_definitions": {
    "p_atk_up": { "display_name": "物攻提升", "direction": "buff", "max_value": 0.50 },
    "p_atk_down": { "display_name": "物攻降低", "direction": "debuff", "max_value": 0.50 },
    "p_def_up": { "display_name": "物防提升", "direction": "buff", "max_value": 0.50 },
    "p_def_down": { "display_name": "物防降低", "direction": "debuff", "max_value": 0.50 },
    "e_atk_up": { "display_name": "属攻提升", "direction": "buff", "max_value": 0.50 },
    "e_atk_down": { "display_name": "属攻降低", "direction": "debuff", "max_value": 0.50 },
    "e_def_up": { "display_name": "属防提升", "direction": "buff", "max_value": 0.50 },
    "e_def_down": { "display_name": "属防降低", "direction": "debuff", "max_value": 0.50 },
    "speed_up": { "display_name": "速度提升", "direction": "buff", "max_value": 0.50 },
    "speed_down": { "display_name": "速度降低", "direction": "debuff", "max_value": 0.50 }
  }
}
```

### data/battle_config.json

```json
{
  "bp_initial": 1,
  "bp_max": 5,
  "bp_regen": 1,
  "bp_boost_max": 3,
  "weakness_multiplier": 2.5,
  "break_damage_multiplier": 2.0,
  "min_damage_threshold": 10,
  "random_variance_min": 0.98,
  "random_variance_max": 1.02,
  "crit_rate_base": 0.05,
  "crit_damage_multiplier": 1.25,
  "back_row_sp_regen_rate": 0.10,
  "back_row_hp_regen_rate": 0.10,
  "grade_base_table": { "1": 1.68, "2": 2.0, "3": 2.3 },
  "attack_attributes": {
    "weapons": ["sword", "spear", "dagger", "axe", "bow", "staff"],
    "elements": ["fire", "ice", "lightning", "wind", "light", "dark"]
  }
}
```
