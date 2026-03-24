# 任务: 核心战斗系统

**输入**: 来自 `/specs/001-core-battle-system/` 的设计文档
**前置条件**: plan.md（必需）, spec.md（必需）, research.md, data-model.md, contracts/

**测试**: 未明确要求 TDD，不生成前置测试任务。通过战斗日志 + 运行时验证。

**组织结构**: 任务按用户故事分组，以便每个故事能够独立实施和测试。

## 格式: `[ID] [P?] [Story] 描述`
- **[P]**: 可以并行运行（不同文件，无依赖关系）
- **[Story]**: 此任务属于哪个用户故事（例如: US1, US2, US3）
- 在描述中包含确切的文件路径

## 路径约定
- Godot 项目根目录: 仓库根目录
- 脚本: `scripts/` 下按职责划分
- 数据: `data/` 目录
- 场景: `scenes/` 目录

---

## 阶段 1: 设置（共享基础设施）

**目的**: Godot 项目初始化和基本目录结构

- [x] T001 创建 Godot 4.x 项目配置文件 project.godot，设置项目名称、窗口大小和渲染模式
- [x] T002 [P] 按照 plan.md 中的项目结构创建目录骨架：scripts/battle/、scripts/actors/、scripts/systems/、scripts/data/、scripts/ui/、data/、scenes/、scenes/ui/、tests/
- [x] T003 [P] 创建 data/battle_config.json，填入 data-model.md 中定义的全局战斗配置参数（bp_initial=1, bp_max=5, break_damage_multiplier=1.5, defense_factor=0.5 等）

---

## 阶段 2: 基础（阻塞前置条件）

**目的**: 在任何用户故事可以实施之前必须完成的核心基础设施

**⚠️ 关键**: 在此阶段完成之前，无法开始任何用户故事工作

- [x] T004 在 scripts/data/data_loader.gd 中实现 DataLoader 类（继承 Node），包含 load_json() 静态方法、JSON 解析错误处理、必填字段校验逻辑，参照 contracts/system-interfaces.md 中 DataLoader 接口的 load_characters/load_enemies/load_skills/load_status_effects/load_battle_config 方法签名
- [x] T005 [P] 在 data/characters.json 中创建 2-3 名测试角色数据，字段遵循 data-model.md 中 PlayerCharacter 的 schema（id, name, max_hp, max_sp, p_atk, p_def, e_atk, e_def, speed, weapon_type, element, skill_ids），包含不同武器类型和元素以覆盖弱点测试
- [x] T006 [P] 在 data/enemies.json 中创建 1 个测试敌人数据，字段遵循 data-model.md 中 Enemy 的 schema（id, name, max_hp, max_sp, p_atk, p_def, e_atk, e_def, speed, weaknesses, max_shield, break_duration, skill_ids），弱点覆盖至少 3 种属性
- [x] T007 [P] 在 data/skills.json 中创建 5-8 个测试技能数据，字段遵循 data-model.md 中 Skill 的 schema，包含：物理普攻（boost_type=hit_count）、元素技能（boost_type=power）、带 Buff 效果的技能、带 Debuff 效果的技能、敌人使用的技能
- [x] T008 [P] 在 data/status_effects.json 中创建效果定义数据，字段遵循 data-model.md 中的 effect_definitions schema，覆盖全部 10 种效果类别（p_atk_up/down, p_def_up/down, e_atk_up/down, e_def_up/down, speed_up/down），设置 max_value=0.50
- [x] T009 在 scripts/actors/actor.gd 中实现 Actor 基类（继承 Node），包含 data-model.md 中定义的 Actor 全部字段、contracts/system-interfaces.md 中 Actor 接口的信号（hp_changed, sp_changed, actor_defeated, row_changed）和公共方法（take_damage, heal_hp, consume_sp, restore_sp, is_alive, swap_row）
- [x] T010 在 scripts/actors/player_actor.gd 中实现 PlayerCharacter 类（继承 Actor），添加 data-model.md 中定义的 BP 相关字段（bp, bp_consumed_this_turn）、排位字段（row）、武器类型和元素字段，实现 init_from_data(data: Dictionary) 方法从 JSON 数据初始化
- [x] T011 在 scripts/actors/enemy_actor.gd 中实现 Enemy 类（继承 Actor），添加 data-model.md 中定义的弱点相关字段（weaknesses, max_shield, current_shield, is_broken, break_duration, break_remaining_turns, revealed_weaknesses），实现 init_from_data(data: Dictionary) 方法从 JSON 数据初始化

**检查点**: 基础就绪 — 数据加载、Actor 模型已可用，可以开始并行实施用户故事

---

## 阶段 3: 用户故事 1 — 弱点探测与击破（优先级: P1）🎯 MVP

**目标**: 实现弱点命中判定、护盾削减、Break 状态触发与恢复的完整流程

**独立测试**: 创建一个 1v1 战斗场景，用不同属性攻击验证弱点探测、护盾削减、Break 触发和恢复

### 用户故事 1 的实施

- [x] T012 [US1] 在 scripts/systems/weakness_system.gd 中实现 WeaknessSystem 类（继承 Node），包含 contracts/system-interfaces.md 中定义的全部信号（weakness_hit, weakness_revealed, shield_broken, break_recovered）和方法（check_weakness, apply_shield_damage, process_break_recovery, is_broken, get_revealed_weaknesses）
- [x] T013 [US1] 在 weakness_system.gd 的 apply_shield_damage 方法中实现核心逻辑：检查属性是否为弱点 → 弱点命中时每 hit 减 1 盾值 → 揭示弱点 → 盾值降至 0 时触发 Break → Break 状态下不再减盾；发出对应信号并输出日志（满足 FR-030 可追溯要求）
- [x] T014 [US1] 在 weakness_system.gd 的 process_break_recovery 方法中实现 Break 恢复逻辑：每回合检查所有 Break 中敌人的 break_remaining_turns → 到期时重置 is_broken=false 并恢复 current_shield 为 max_shield → 发出 break_recovered 信号

**检查点**: 此时，弱点探测、护盾削减、Break 触发与恢复流程应当完全可用

---

## 阶段 4: 用户故事 2 — BP 积攒与技能强化（优先级: P1）

**目标**: 实现 BP 消耗、恢复、上限管理和 Boost 倍率/段数计算

**独立测试**: 在单角色场景中验证 BP 初始值 1、消耗后扣减、未消耗时 +1 恢复、上限 5 不溢出

### 用户故事 2 的实施

- [x] T015 [US2] 在 scripts/systems/bp_system.gd 中实现 BPSystem 类（继承 Node），包含 contracts/system-interfaces.md 中定义的全部信号（bp_changed, bp_consumed, bp_regenerated）和方法（consume_bp, process_bp_regen, get_boost_multiplier, get_boost_hit_count, can_consume, reset_turn_flags）
- [x] T016 [US2] 在 bp_system.gd 的 consume_bp 方法中实现消耗逻辑：验证 amount 在 1~bp_boost_max(3) 范围内 → 检查 can_consume → 扣减 bp → 标记 bp_consumed_this_turn=true → 发出信号
- [x] T017 [US2] 在 bp_system.gd 的 process_bp_regen 方法中实现回合结束 BP 恢复：遍历队伍中 bp_consumed_this_turn=false 的角色 → bp += bp_regen(1) → 不超过 bp_max(5) → 发出 bp_regenerated 信号
- [x] T018 [US2] 在 bp_system.gd 中实现 get_boost_multiplier 和 get_boost_hit_count 方法：根据 skill.boost_type 选择计算方式 → boost_type=power 时返回 1 + skill.boost_modifier × bp_amount → boost_type=hit_count 时返回 skill.hit_count + bp_amount

**检查点**: 此时，BP 的完整生命周期（初始化 → 消耗 → 恢复 → 上限）和 Boost 计算应当完全可用

---

## 阶段 5: 用户故事 3 — 前排后排交替（优先级: P2）

**目标**: 实现前后排阵型管理、行动顺序过滤、后排自动恢复和交换操作

**独立测试**: 创建 8 人队伍（4 前排 + 4 后排）场景，验证行动顺序仅含前排、后排 SP 恢复、交换操作即时生效、前排全灭后排自动补位

### 用户故事 3 的实施

- [x] T019 [US3] 在 scripts/battle/action_queue.gd 中实现 ActionQueue 类（继承 Node），包含：build_queue(front_row, enemies) 方法按速度排序生成行动顺序 → 仅包含前排存活角色和存活未 Break 敌人 → Break 恢复的敌人优先行动排序
- [x] T020 [US3] 在 player_actor.gd 中添加排位交换方法 swap_with(other: PlayerCharacter)：交换两者的 row 值（front↔back）→ 发出 row_changed 信号
**检查点**: 此时，前后排行动顺序过滤和排位交换应当完全可用（后排恢复和自动补位逻辑在阶段 8 T032 的 TURN_END 中实现）

---

## 阶段 6: 用户故事 4 — Buff/Debuff 叠加管理（优先级: P2）

**目标**: 实现 Buff/Debuff 施加、同源刷新/异源叠加规则、持续时间倒计时和乘区值计算

**独立测试**: 创建多角色场景，验证同源仅刷新时间、异源叠加数值（到上限）、到期自动移除、乘区值正确计算

### 用户故事 4 的实施

- [x] T023 [US4] 在 scripts/systems/buff_debuff_system.gd 中实现 BuffDebuffSystem 类（继承 Node），包含 contracts/system-interfaces.md 中定义的全部信号（effect_applied, effect_refreshed, effect_expired, effect_stacked）和方法（apply_effect, process_turn_end, get_multiplier_for, get_active_effects, remove_all_effects）
- [x] T024 [US4] 在 buff_debuff_system.gd 的 apply_effect 方法中实现叠加规则：检查目标现有同类效果 → 同 source_actor_id + 同 source_skill_id 时仅刷新 remaining_turns → 不同来源时加法叠加 value（累加至 max_value 上限） → 按施加时间 FIFO 顺序管理效果列表 → 发出对应信号（effect_applied / effect_refreshed / effect_stacked）
- [x] T025 [US4] 在 buff_debuff_system.gd 的 process_turn_end 方法中实现倒计时：遍历所有 actor 的 status_effects → remaining_turns -= 1 → 降至 0 时从列表移除并发出 effect_expired 信号
- [x] T026 [US4] 在 buff_debuff_system.gd 的 get_multiplier_for 方法中实现乘区值计算：汇总目标身上所有 effect_type 匹配的效果值 → 返回 1.0 + Σ(value)，结果受 max_value 上限约束。实现 get_zone_multipliers 方法：按 5 个乘区（active/passive/ultimate/beast/divine）分别计算各区内 3 个子维度（base_stat/resistance/damage_bonus）的加算值再相乘，返回各区倍率 Dictionary → 用于 DamageCalculator 查询

**检查点**: 此时，Buff/Debuff 的施加、叠加、倒计时和乘区值查询应当完全可用

---

## 阶段 7: 用户故事 1+2+4 集成 — 伤害计算引擎

**目标**: 实现多乘区伤害公式，集成 Break 倍率、Buff/Debuff 乘区和 BP Boost 倍率，输出完整计算日志

**独立测试**: 传入预设参数调用 calculate_damage，验证日志输出的每个乘区值和最终伤害是否符合 research.md 中描述的公式

### 集成实施

- [x] T027 [US1] [US2] [US4] 在 scripts/systems/damage_calculator.gd 中实现 DamageCalculator 类（继承 Node），包含 contracts/system-interfaces.md 中定义的 damage_calculated 信号和 calculate_damage / calculate_base_damage 方法
- [x] T028 [US1] [US2] [US4] 在 damage_calculator.gd 的 calculate_damage 方法中实现完整伤害公式：(1) 计算 base_damage = (atk - def) × skill_power → (2) 计算 Boost = 1 + skill.boost_modifier × bp_amount → (3) 从 BuffDebuffSystem 获取 5 个乘区倍率（主动/被动/必杀/支炎兽/神兽）并相乘得 BUFF总乘区 → (4) 计算通用补正: 弱点×2.5 / Break×2.0 / 取较高者 → (5) 计算 Grade补正 = grade_base_table[attacker.grade] / grade_base_table[target.grade] → (6) 判定暴击×1.25 → (7) 随机波动 0.98~1.02 → (8) 若伤害<10则随机1~10 → (9) 按 hit_count 逐段计算 → (10) 组装含 5 乘区明细的 log Dictionary 并发出 damage_calculated 信号
- [x] T029 [US1] [US2] [US4] 在 scripts/ui/battle_log.gd 中实现 BattleLog 类（继承 Node），监听 DamageCalculator.damage_calculated 信号 → 将 log Dictionary 格式化为可读字符串输出到控制台和 UI 面板，格式参照 quickstart.md 中的日志示例

**检查点**: 此时，伤害计算引擎应当能够正确组装所有乘区并输出完整可追溯日志

---

## 阶段 8: 用户故事 5 — 完整战斗流程（优先级: P3）

**目标**: 实现 BattleManager 状态机驱动的完整回合流程，集成所有子系统，加入敌方 AI 和基础 UI

**独立测试**: 运行 battle_scene.tscn，从战斗开始到胜利/失败的完整流程，验证所有子系统协同运行

### 用户故事 5 的实施

- [x] T030 [US5] 在 scripts/battle/battle_manager.gd 中实现 BattleManager 类（继承 Node），包含 contracts/system-interfaces.md 中定义的全部信号和方法，使用 enum BattleState 定义状态机（INACTIVE, BATTLE_START, TURN_START, PLAYER_COMMAND, EXECUTE_ACTIONS, TURN_END, CHECK_RESULT, BATTLE_END），实现 transition_to 和 _enter_state 方法驱动流程转换
- [x] T031 [US5] 在 battle_manager.gd 的 start_battle 方法中实现战斗初始化：接收 player_party 和 enemy_party → 初始化所有角色 BP 为 battle_config.bp_initial → 构建首回合 ActionQueue → 转入 TURN_START
- [x] T032 [US5] 在 battle_manager.gd 中实现完整回合循环：TURN_START（重置 BP 标志、构建行动队列）→ PLAYER_COMMAND（等待玩家为每个前排角色提交指令）→ EXECUTE_ACTIONS（按队列顺序执行每个行动：调用 DamageCalculator 计算伤害 → 调用 WeaknessSystem 处理弱点 → 调用 BuffDebuffSystem 施加效果 → 调用 Actor.take_damage 扣血 → 被击败时检查前排存活数并从后排自动补位）→ TURN_END（按固定顺序处理：① BuffDebuff 倒计时与到期移除 → ② Break 恢复检查 → ③ BP 恢复 → ④ 后排 HP/SP 恢复）→ CHECK_RESULT（胜负判定）→ 循环或结束
- [x] T033 [US5] 在 scripts/battle/battle_ai.gd 中实现 BattleAI 类（继承 Node），提供 choose_action(enemy: Enemy, player_party: Array) -> Dictionary 方法：随机选择一个可用技能 → 随机选择一个前排存活目标 → 返回 action Dictionary
- [x] T034 [P] [US5] 在 scripts/ui/command_menu.gd 中实现 CommandMenu 类（继承 Control），提供基础指令选择界面：显示当前行动角色信息 → 列出可用指令（攻击/技能/BP 强化/交换）→ 选择目标 → 选择 BP 消耗量 → 发出 command_submitted 信号
- [x] T035 [P] [US5] 在 scripts/ui/status_panel.gd 中实现 StatusPanel 类（继承 Control），显示前排角色的 HP/SP/BP 状态、敌人的 HP/盾值/弱点（已揭示的）和 Break 状态，监听 Actor 信号实时更新
- [x] T036 [US5] 在 scenes/battle_scene.tscn 中搭建战斗主场景节点树：BattleScene(Node2D) → BattleManager(Node) + Systems(Node) 含 WeaknessSystem/BPSystem/BuffDebuffSystem/DamageCalculator + ActorContainer(Node2D) 含 PlayerParty/EnemyParty + BattleUI(Control) 含 CommandMenu/StatusPanel/BattleLog，在 _ready() 中连接所有子系统信号
- [x] T037 [US5] 在 scenes/battle_scene.tscn 附带的脚本 scripts/battle/battle_scene.gd 中实现场景初始化：调用 DataLoader 加载所有 JSON 数据 → 实例化 2-3 名 PlayerCharacter（前排）和 1 名 Enemy → 连接 UI 信号到 BattleManager → 调用 battle_manager.start_battle() 启动战斗
- [x] T038 [US5] 在 battle_manager.gd 中实现胜负判定：CHECK_RESULT 阶段检查所有敌人 is_alive → 全灭则发出 battle_ended("victory") → 检查全部玩家角色（前排+后排）is_alive → 全灭则发出 battle_ended("defeat") → 否则转入下一回合 TURN_START

**检查点**: 所有用户故事现在应该独立功能化，完整战斗流程可从头到尾运行

---

## 阶段 9: 完善与横切关注点

**目的**: 影响多个用户故事的改进

- [x] T039 [P] 在 scenes/actor_display.tscn 中创建角色/敌人的占位符显示节点（Sprite2D + Label），用于在战斗场景中可视化前排/后排阵型和敌人位置
- [x] T040 [P] 在 scenes/ui/battle_ui.tscn 中搭建战斗 UI 场景，包含 CommandMenu、StatusPanel 和 BattleLog 的布局
- [x] T041 对所有子系统的日志输出进行统一格式化（前缀标识：[WeaknessSystem]、[BPSystem]、[BuffDebuff]、[DamageCalc]、[BattleManager]），确保 FR-029/FR-030 可追溯要求满足
- [x] T042 运行 quickstart.md 中描述的完整验证流程，确认战斗日志输出与 data/ 中数据定义一致，所有乘区计算可追溯

---

## 依赖关系与执行顺序

### 阶段依赖关系

- **设置（阶段 1）**: 无依赖关系 — 可立即开始
- **基础（阶段 2）**: 依赖于设置完成 — 阻塞所有用户故事
- **US1 弱点击破（阶段 3）**: 依赖于基础阶段的 Actor 模型和 DataLoader
- **US2 BP 系统（阶段 4）**: 依赖于基础阶段的 PlayerCharacter 模型
- **US3 前后排（阶段 5）**: 依赖于基础阶段的 Actor 模型
- **US4 Buff/Debuff（阶段 6）**: 依赖于基础阶段的 Actor 模型
- **伤害计算集成（阶段 7）**: 依赖于 US1 + US2 + US4 完成
- **US5 完整流程（阶段 8）**: 依赖于阶段 3~7 全部完成
- **完善（阶段 9）**: 依赖于阶段 8 完成

### 用户故事依赖关系

```
            ┌─── US1 弱点击破 (P1) ────┐
            │                           │
基础 ───────┼─── US2 BP 系统 (P1) ──────┼─── 伤害计算集成 ───┐
            │                           │                    │
            ├─── US3 前后排 (P2) ───────┼────────────────────┼─── US5 完整流程 (P3) ──── 完善
            │                           │                    │
            └─── US4 Buff/Debuff (P2) ──┘────────────────────┘
```

### 每个用户故事内部

- 模型/数据在系统逻辑之前
- 核心实施在集成之前
- 故事完成后才移至下一个优先级

### 并行机会

- T002, T003 可并行（不同文件）
- T005, T006, T007, T008 可并行（独立 JSON 文件）
- US1（阶段 3）、US2（阶段 4）、US3（阶段 5）、US4（阶段 6）在基础层完成后可并行开始
- T034, T035 可并行（不同 UI 组件）
- T039, T040 可并行（不同场景文件）

---

## 并行示例: 基础阶段完成后

```bash
# 四个用户故事可同时启动：
任务组 A: T012~T014 (US1 弱点击破)
任务组 B: T015~T018 (US2 BP 系统)
任务组 C: T019~T022 (US3 前后排)
任务组 D: T023~T026 (US4 Buff/Debuff)
```

---

## 实现策略

**MVP 范围**: 阶段 1~4（设置 + 基础 + US1 弱点击破 + US2 BP 系统）即构成最小可验证 MVP。此时可在控制台中验证弱点命中、Break 触发和 BP 系统逻辑。

**增量交付**:
1. **MVP**: 阶段 1-4 → 弱点 + BP 核心机制可验证
2. **扩展**: 阶段 5-6 → 前后排 + Buff/Debuff 战术层
3. **集成**: 阶段 7 → 伤害计算全链路可追溯
4. **完整 Demo**: 阶段 8-9 → 可运行的战斗场景
