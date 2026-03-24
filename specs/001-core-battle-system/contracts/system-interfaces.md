# 子系统接口合同: 核心战斗系统

**功能**: 001-core-battle-system
**日期**: 2026-03-23
**类型**: GDScript 内部系统接口（信号 + 公共方法）

本项目是 Godot 游戏 Demo，无外部 API。以下定义各子系统向 BattleManager
和其他系统暴露的公共接口合同。

---

## 1. BattleManager 接口

**职责**: 回合流程控制、状态机驱动、协调子系统

### 信号

```
signal battle_started()
signal battle_ended(result: String)           # "victory" | "defeat"
signal turn_started(turn_number: int)
signal turn_ended(turn_number: int)
signal phase_changed(old_phase: int, new_phase: int)
signal action_executed(actor: Actor, action: Dictionary)
```

### 公共方法

```
start_battle(player_party: Array[PlayerCharacter], enemy_party: Array[Enemy]) -> void
  # 初始化战斗，设置行动顺序，进入 BATTLE_START 阶段

submit_player_command(actor: PlayerCharacter, command: Dictionary) -> void
  # 接收玩家指令。command 格式:
  # { "type": "attack"|"skill"|"defend"|"swap",
  #   "target": Actor,
  #   "skill_id": String,        # type=skill 时
  #   "bp_amount": int,           # 0~3
  #   "swap_target": Actor }      # type=swap 时

get_action_queue() -> Array[Dictionary]
  # 返回当前回合的行动顺序列表

get_current_phase() -> int
  # 返回当前战斗阶段枚举值

get_turn_number() -> int
  # 返回当前回合数
```

---

## 2. WeaknessSystem 接口

**职责**: 弱点判定、护盾削减、Break 状态管理

### 信号

```
signal weakness_hit(target: Enemy, attribute: String, shield_remaining: int)
signal weakness_revealed(target: Enemy, attribute: String)
signal shield_broken(target: Enemy)
signal break_recovered(target: Enemy, new_shield: int)
```

### 公共方法

```
check_weakness(target: Enemy, attribute: String) -> bool
  # 检查目标是否对该属性存在弱点。返回 true/false。

apply_shield_damage(target: Enemy, attribute: String, hits: int) -> Dictionary
  # 对目标施加弱点命中。返回:
  # { "is_weak": bool, "shield_reduced": int, "shield_remaining": int, "broke": bool }

process_break_recovery(enemies: Array[Enemy]) -> Array[Enemy]
  # 回合结束时处理 Break 恢复。返回本回合恢复的敌人列表。

is_broken(target: Enemy) -> bool
  # 检查目标是否处于 Break 状态。

get_revealed_weaknesses(target: Enemy) -> Array[String]
  # 返回目标已揭示的弱点列表。
```

---

## 3. BPSystem 接口

**职责**: BP 获得、消耗、Boost 倍率计算

### 信号

```
signal bp_changed(actor: PlayerCharacter, old_bp: int, new_bp: int)
signal bp_consumed(actor: PlayerCharacter, amount: int)
signal bp_regenerated(actor: PlayerCharacter, amount: int)
```

### 公共方法

```
consume_bp(actor: PlayerCharacter, amount: int) -> bool
  # 消耗 BP。若不足返回 false，否则扣减并标记 bp_consumed_this_turn。

process_bp_regen(party: Array[PlayerCharacter]) -> void
  # 回合结束时处理 BP 自然恢复。未消耗 BP 的角色 +1。

get_boost_multiplier(skill: Dictionary, bp_amount: int) -> float
  # 根据技能数据和 BP 消耗数返回 Boost 倍率。

get_boost_hit_count(skill: Dictionary, bp_amount: int) -> int
  # 根据技能数据和 BP 消耗数返回 Boost 后攻击段数。

can_consume(actor: PlayerCharacter, amount: int) -> bool
  # 检查是否有足够 BP 可消耗。

reset_turn_flags(party: Array[PlayerCharacter]) -> void
  # 回合开始时重置 bp_consumed_this_turn 标志。
```

---

## 4. BuffDebuffSystem 接口

**职责**: 状态效果施加、叠加规则、倒计时、乘区计算

### 信号

```
signal effect_applied(target: Actor, effect: Dictionary)
signal effect_refreshed(target: Actor, effect: Dictionary)
signal effect_expired(target: Actor, effect: Dictionary)
signal effect_stacked(target: Actor, effect: Dictionary, new_value: float)
```

### 公共方法

```
apply_effect(target: Actor, effect_data: Dictionary, source_actor_id: String, source_skill_id: String) -> void
  # 施加一个 Buff/Debuff 效果到目标。
  # effect_data: { "effect_type": String, "value": float, "duration": int }
  # 内部处理叠加规则（同源刷新 / 异源叠加）。

process_turn_end(actors: Array[Actor]) -> void
  # 回合结束时所有效果 remaining_turns -= 1，移除到期效果。

get_multiplier_for(actor: Actor, effect_type: String) -> float
  # 获取某个效果类别的总乘区值。
  # 返回 1.0 + Σ(同类效果值)，已考虑叠加上限。

get_zone_multipliers(actor: Actor, damage_type: String) -> Dictionary
  # 获取 5 个乘区各自的总倍率值，用于 DamageCalculator。
  # 返回: { "active": float, "passive": float, "ultimate": float, "beast": float, "divine": float }

get_active_effects(actor: Actor) -> Array[Dictionary]
  # 返回目标所有活跃效果列表。

remove_all_effects(actor: Actor) -> void
  # 清除目标所有 Buff/Debuff（角色死亡时调用）。
```

---

## 5. DamageCalculator 接口

**职责**: 伤害公式计算、乘区组装、日志输出

### 信号

```
signal damage_calculated(log_entry: Dictionary)
  # 每次伤害计算完成后发出，附带完整计算日志
```

### 公共方法

```
calculate_damage(attacker: Actor, target: Actor, skill: Dictionary, bp_amount: int, context: Dictionary) -> Dictionary
  # 计算一次攻击的伤害值。
  # context: { "is_broken": bool, "is_weak": bool }
  # 返回:
  # {
  #   "total_damage": int,
  #   "hits": Array[int],           # 每段伤害列表
  #   "is_critical": bool,
  #   "log": {
  #     "base_damage": float,       # (atk - def) × skill_power
  #     "skill_power": float,
  #     "boost_multiplier": float,  # 1 + boost_modifier × boost_level
  #     "buff_zones": {             # 5 个乘区明细
  #       "active": float,
  #       "passive": float,
  #       "ultimate": float,
  #       "beast": float,
  #       "divine": float
  #     },
  #     "buff_total": float,        # 5 个乘区之积
  #     "weakness_multiplier": float, # 2.5(弱点) / 2.0(Break) / 1.0
  #     "grade_multiplier": float,
  #     "crit_multiplier": float,
  #     "random_factor": float,
  #     "final_per_hit": float,
  #     "hit_count": int,
  #     "total": int
  #   }
  # }

calculate_base_damage(atk: int, def: int, power: float) -> float
  # 计算基础伤害值: (atk - def) × power。
```

---

## 6. Actor 接口

**职责**: 参战单位数据容器、HP/SP 操作

### 信号

```
signal hp_changed(actor: Actor, old_hp: int, new_hp: int)
signal sp_changed(actor: Actor, old_sp: int, new_sp: int)
signal actor_defeated(actor: Actor)
signal row_changed(actor: Actor, old_row: String, new_row: String)
```

### 公共方法

```
take_damage(amount: int) -> int
  # 扣减 HP，返回实际伤害值。HP 不低于 0。触发 hp_changed / actor_defeated。

heal_hp(amount: int) -> int
  # 恢复 HP，不超过 max_hp。返回实际恢复量。

consume_sp(amount: int) -> bool
  # 消耗 SP。不足返回 false。

restore_sp(amount: int) -> int
  # 恢复 SP，不超过 max_sp。返回实际恢复量。

is_alive() -> bool
  # 返回 current_hp > 0。

swap_row(new_row: String) -> void
  # 设置排位。
```

---

## 7. DataLoader 接口

**职责**: JSON 数据文件加载、校验、缓存

### 公共方法

```
load_characters() -> Array[Dictionary]
  # 加载并校验 data/characters.json。

load_enemies() -> Array[Dictionary]
  # 加载并校验 data/enemies.json。

load_skills() -> Array[Dictionary]
  # 加载并校验 data/skills.json。

load_status_effects() -> Dictionary
  # 加载并校验 data/status_effects.json。

load_battle_config() -> Dictionary
  # 加载 data/battle_config.json。

get_skill_by_id(id: String) -> Dictionary
  # 按 ID 查询已缓存的技能数据。

get_character_by_id(id: String) -> Dictionary
  # 按 ID 查询已缓存的角色数据。

get_enemy_by_id(id: String) -> Dictionary
  # 按 ID 查询已缓存的敌人数据。
```
