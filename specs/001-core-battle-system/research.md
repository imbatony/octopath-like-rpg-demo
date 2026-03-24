# 阶段 0 研究报告: 核心战斗系统

**日期**: 2026-03-23 | **关联**: [plan.md](plan.md) · [spec.md](spec.md)

---

## Topic 1: Godot 4.x 架构最佳实践（回合制 RPG 战斗系统）

### 1.1 节点结构选择: Node vs Resource vs RefCounted

| 类型 | 继承链 | 内存管理 | 适用场景 |
|------|--------|----------|----------|
| **Node** | Object → Node | 手动 (free/queue_free) 或随父节点释放 | 需要场景树生命周期、`_process()`、信号连接的对象。如 BattleManager、UI 组件、ActorDisplay |
| **Resource** | Object → RefCounted → Resource | 引用计数自动释放 | 可序列化的纯数据容器。如角色模板、技能定义、Buff 定义。可在 Inspector 中编辑，可保存为 `.tres` 文件 |
| **RefCounted** | Object → RefCounted | 引用计数自动释放 | 轻量级逻辑对象，不需要序列化也不需要场景树。如 DamageCalculator 的中间计算结果、临时状态对象 |
| **Object** | Object | 手动 (`free()`) | 最轻量，但需手动管理内存。除非极端性能需求，否则优先用 RefCounted |

**战斗系统推荐结构**:

```
BattleScene (Node2D)                 ← 场景根节点
├── BattleManager (Node)             ← 回合流程 FSM，通过信号驱动流程
├── Systems (Node)                   ← 子系统容器
│   ├── WeaknessSystem (Node)        ← 弱点/破盾逻辑
│   ├── BPSystem (Node)              ← BP 资源管理
│   ├── BuffDebuffSystem (Node)      ← 状态效果管理
│   └── DamageCalculator (Node)      ← 伤害计算引擎
├── ActorContainer (Node2D)          ← 所有参战单位的父节点
│   ├── PlayerParty (Node2D)
│   └── EnemyParty (Node2D)
├── BattleUI (Control)               ← UI 层
└── BattleLog (Node)                 ← 日志系统
```

**关键原则**（来源: Godot 官方文档 Best Practices）:
- 场景应尽量**无外部依赖**（self-contained）
- 使用**依赖注入**：高层 API 向低层注入依赖，而非低层主动查找全局对象
- 优先用**信号**响应行为（observer 模式），而非直接调用
- 子系统若仅做数据处理不需要场景树生命周期，可考虑 Resource/RefCounted；但作为 Node 挂载更方便管理生命周期和调试

### 1.2 信号驱动的解耦通信

GDScript 信号是 Godot 的核心 observer 模式实现。战斗系统中的典型信号流:

```gdscript
# BattleManager 定义信号
signal turn_started(actor: Actor)
signal turn_ended(actor: Actor)
signal action_executed(action: Dictionary)
signal battle_state_changed(old_state: int, new_state: int)

# WeaknessSystem 定义信号
signal shield_hit(target: Actor, damage_to_shield: int, remaining: int)
signal shield_broken(target: Actor)
signal break_recovered(target: Actor)

# BPSystem 定义信号
signal bp_changed(actor: Actor, old_bp: int, new_bp: int)
signal bp_consumed(actor: Actor, amount: int)

# BuffDebuffSystem 定义信号
signal buff_applied(target: Actor, effect: Dictionary)
signal buff_expired(target: Actor, effect: Dictionary)
```

**连接方式**:
```gdscript
# 在 BattleScene._ready() 中连接各子系统信号
weakness_system.shield_broken.connect(battle_manager._on_shield_broken)
battle_manager.turn_started.connect(bp_system._on_turn_started)
battle_manager.turn_started.connect(buff_debuff_system._on_turn_started)
```

**最佳实践**（来源: Godot 官方文档 Scene Organization）:
- 信号名使用过去时动词: `entered`, `skill_activated`, `shield_broken`
- 兄弟节点不应直接互知，由共同祖先或中介者协调通信
- 优先用信号"响应"行为，用方法调用"启动"行为

### 1.3 JSON 数据加载模式

Godot 4.x 内置 `JSON` 类（继承 Resource < RefCounted < Object）。

**推荐加载模式**:
```gdscript
# data_loader.gd
class_name DataLoader
extends Node

static func load_json(path: String) -> Variant:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        push_error("DataLoader: Cannot open file: %s (error: %s)" % [path, FileAccess.get_open_error()])
        return null
    var text := file.get_as_text()
    file.close()

    var json := JSON.new()
    var error := json.parse(text)
    if error != OK:
        push_error("DataLoader: JSON parse error at line %d: %s" % [json.get_error_line(), json.get_error_message()])
        return null
    return json.data

# 也可用静态方法一行解析（不带错误处理）
# var data = JSON.parse_string(text)  # 失败返回 null
```

**校验模式**:
```gdscript
static func validate_character(data: Dictionary) -> bool:
    var required_keys := ["id", "name", "hp", "sp", "p_atk", "p_def", "e_atk", "e_def", "speed", "weaknesses"]
    for key in required_keys:
        if not data.has(key):
            push_error("DataLoader: Character missing required key: %s" % key)
            return false
    return true
```

**注意事项**（来源: Godot 官方 JSON 类文档）:
- `JSON.parse_string()` 是静态方法，失败返回 `null`，不带详细错误信息
- `JSON.new().parse()` 是实例方法，可获取 `get_error_line()` 和 `get_error_message()`
- JSON 数字全部解析为 `float`，需要整数时手动 `int()` 转换
- 尾逗号会被静默忽略（非标准 JSON 行为）

### 1.4 战斗流程状态机模式

```gdscript
# battle_manager.gd
class_name BattleManager
extends Node

enum BattleState {
    INACTIVE,
    BATTLE_START,
    TURN_START,
    PLAYER_COMMAND,    # 等待玩家输入指令
    EXECUTE_ACTIONS,   # 按速度排序执行行动
    TURN_END,          # 处理回合结束（Buff 倒计时、BP 回复等）
    CHECK_RESULT,      # 检查胜负
    BATTLE_END
}

var current_state: BattleState = BattleState.INACTIVE

func transition_to(new_state: BattleState) -> void:
    var old_state := current_state
    current_state = new_state
    battle_state_changed.emit(old_state, new_state)
    _enter_state(new_state)

func _enter_state(state: BattleState) -> void:
    match state:
        BattleState.BATTLE_START:
            _initialize_battle()
        BattleState.TURN_START:
            _begin_turn()
        BattleState.PLAYER_COMMAND:
            _await_player_input()
        BattleState.EXECUTE_ACTIONS:
            _execute_all_actions()
        BattleState.TURN_END:
            _process_turn_end()
        BattleState.CHECK_RESULT:
            _check_battle_result()
        BattleState.BATTLE_END:
            _finalize_battle()
```

### 1.5 Autoload（单例）使用指南

**适合 Autoload 的系统**（来源: Godot 官方文档 Autoloads vs Regular Nodes）:
- 管理**自身内部信息**、不侵入其他对象数据的系统
- 范围广泛的任务系统，如全局配置管理器、全局事件总线
- 例如: `GameConfig`（全局配置）、`EventBus`（全局事件总线）

**不适合 Autoload 的场景**:
- 管理其他对象数据的 Manager 类（增加耦合、难以定位 bug）
- 每个场景可以自包含解决的功能

**本项目推荐**:
- `DataLoader` → **可以**作为 Autoload（全局数据缓存，只读）
- `BattleManager` → **不应**作为 Autoload（属于战斗场景局部，应作为场景内 Node）
- `EventBus`（可选）→ 如果需要跨系统事件，可作为 Autoload 全局事件总线
- GDScript 4.1+ 支持 `static var`，简单的全局共享数据无需 Autoload

---

## Topic 2: CotC 弱点击破（Break/Shield）系统

### 2.1 盾值（Shield Point / SP）系统

- 每个敌人拥有一个**盾值（シールドポイント / Shield Point）**，显示在敌方头顶
- 使用敌人的**弱点属性**攻击时，每次命中减少 1 点盾值
- 非弱点攻击**不减少**盾值
- 盾值降至 0 时触发**击破（Break）**状态

### 2.2 弱点数量

- 敌人通常拥有 **2~6 个弱点**（普通杂兵 2~3 个，BOSS 可达 5~7 个）
- 弱点类型来自 8 种物理武器（剑、枪、匕首、斧、弓、杖、扇、书）和 6 种属性魔法（火、冰、雷、风、光、暗）
- 弱点初始状态为**未发现（隐藏）**，使用对应属性/武器攻击后或通过「解析」技能揭示
- ⚠️ *精确弱点数量因敌人而异，以上为常见范围*

### 2.3 初始盾值

- 普通敌人: 通常 **2~5** 点盾
- 精英敌人: **5~10** 点盾
- BOSS: **8~15+** 点盾（部分高难度 BOSS 更高）
- ⚠️ *具体数值根据敌人 JSON 数据定义，Demo 中建议普通怪 3，BOSS 8-10*

### 2.4 Break 状态

- **持续时间**: 被击破后，敌人**跳过下一回合的行动**（即本回合剩余 + 下一个完整回合无法行动），相当于实质 **1 个完整回合** 的眩晕效果
- **Break 恢复后**：
  - 盾值**完全恢复**到初始最大值
  - 从 Break 恢复的回合，该敌人**优先行动**（行动顺序排到最前）
- **Break 中受到的伤害**: 所有攻击伤害获得 **约 1.5 倍~2.0 倍** 的加成倍率
  - ⚠️ *CotC 社区广泛认可的 Break 倍率约为 **×1.5**（保守值），部分资料记载 ×2.0。Demo 建议使用 **1.5** 作为默认值，在 JSON 中可配置*

### 2.5 Break 状态下命中弱点

- Break 状态中，弱点命中**不再减少盾值**（盾值已为 0）
- 弱点攻击仍然正常造成伤害（含 Break 加成）
- 盾值在 Break 恢复时才重新填满

---

## Topic 3: CotC BP（Boost Point）系统

### 3.1 基本规则

| 属性 | 值 | 说明 |
|------|-----|------|
| **战斗开始 BP** | **1** | 每个角色进入战斗时持有 1 BP |
| **每回合 BP 回复** | **+1** | 每回合开始时自动获得 1 BP（前提: 上一回合未消耗 BP） |
| **BP 上限** | **5** | 最多持有 5 BP，超出不再累积 |
| **消耗 BP 后下回合** | **不回复** | 本回合使用了 BP 的角色，下一回合不获得自然回复 |

### 3.2 BP Boost 效果

每次使用 BP 消耗 1 点，最多一次消耗 **3 BP**（可 Boost 至 MAX 即 3 级）:

**对普通攻击（通常攻击）的效果**:
| Boost 等级 | BP 消耗 | 攻击次数 |
|-----------|---------|---------|
| 无 Boost | 0 | 1 次 |
| Boost 1 | 1 | 2 次 |
| Boost 2 | 2 | 3 次 |
| Boost MAX | 3 | 4 次 |

- 每次命中均独立判定弱点减盾（重要: 对破盾效率极高）
- 每次命中伤害 = 基础伤害（不衰减，或有微小衰减因子，Demo 中建议不衰减简化处理）

**对技能（アビリティ）的效果**:
| Boost 等级 | BP 消耗 | 效果 |
|-----------|---------|------|
| 无 Boost | 0 | 基础威力 ×1.0 |
| Boost 1 | 1 | 威力提升（约 ×1.5 或技能定义的增幅） |
| Boost 2 | 2 | 威力提升（约 ×2.0 或技能定义的增幅） |
| Boost MAX | 3 | 威力提升（约 ×2.5 或技能定义的增幅） |

- 具体倍率因技能而异，由技能 JSON 数据中 `boost_multipliers: [1.0, 1.5, 2.0, 2.5]` 定义
- ⚠️ *实际游戏中部分技能的 Boost 效果为提升 hit 数而非威力，Demo 中技能数据可逐个配置*

### 3.3 BP 消耗规则

- 最少消耗 0 BP，最多消耗 3 BP（一次行动）
- 消耗 BP 后，**当前回合** 仍正常执行行动
- **下一回合开始时不回复 BP**（跳过 1 次自然回复）
- BP 不能透支（低于 0）

---

## Topic 4: CotC Buff/Debuff 叠加规则

### 4.1 Buff/Debuff 分类

主要类别（乗区 / 倍率区间）:

| 类别 | 日文/游戏术语 | 说明 |
|------|-------------|------|
| 物理攻击力 UP/DOWN | 物攻アップ/ダウン | 影响物理攻击伤害 |
| 属性攻击力 UP/DOWN | 属攻アップ/ダウン | 影响属性魔法伤害 |
| 物理防御力 UP/DOWN | 物防アップ/ダウン | 影响受到的物理伤害 |
| 属性防御力 UP/DOWN | 属防アップ/ダウン | 影响受到的属性伤害 |
| 速度 UP/DOWN | 速度アップ/ダウン | 影响行动顺序 |
| 会心（暴击率）UP | 会心アップ | 增加暴击概率 |
| 特殊倍率 | 各種固有効果 | 特定技能附加的独立倍率区间 |

### 4.2 叠加规则

**同一来源 vs 不同来源**:
- **同一类别、同一来源**（如同一技能重复使用）: 通常**刷新持续时间**，不叠加数值
- **同一类别、不同来源**（如不同角色的物攻 UP 技能）: **加法叠加**效果值（累加至 max_value 上限），持续时间独立计算
- ⚠️ *本 Demo 统一采用加法叠加规则（受 max_value 上限约束），简化了原作中部分取最高值的行为*

**持续时间**:
- 典型 Buff/Debuff 持续 **2~3 回合**（由技能定义）
- 重复施放通常**刷新**持续时间到最大值
- 自然衰减: 每回合结束时倒计时 -1，降至 0 时移除

### 4.3 最大叠加限制

- 同一类别同一方向通常只保留 **1 个**最高效果（非叠加型）
- 对于标记为可叠加的效果，社区常见上限约 **2~3 层**
- Demo 建议: 默认不叠加数值（取最高值 + 刷新时间），可叠加类在 JSON 中特别标记

### 4.4 主动 vs 被动 Buff

- **主动 Buff（Active）**: 通过技能施放，有持续时间，显示图标和倒计时
- **被动 Buff（Passive / Support Skill）**: 来自支援技能（被动技能），永久生效无持续时间限制
- 两者属于**不同乗区**，在伤害公式中独立相乘

### 4.5 乗区（倍率区间）概念

CotC 的伤害公式将所有倍率分为多个**独立乘法区间**（乗区）。同一乗区内的效果**加算**，不同乗区之间**乘算**。

这意味着:
- 两个物攻 UP (+30% 和 +20%) 在同一乗区 → 加算: 1.0 + 0.3 + 0.2 = ×1.5
- 物攻 UP 和 Break 倍率在不同乗区 → 乘算: 1.5 × 1.5 = ×2.25

这个设计使得来自不同来源的增伤效果有巨大的乘法收益。

---

## Topic 5: CotC 伤害计算公式

> 来源: 浮玉人伤害计算器 (http://154.9.228.169:50000) + 英文 Wiki 公式

### 5.1 完整伤害公式

```
最终伤害 = (攻击值 - 敌防) × 技能威力 × (1 + Boost系数 × Boost等级)
           × BUFF总乘区 × 通用补正 × Grade补正 × 暴击倍率 × 随机波动
```

若最终伤害 < 10，则改为随机 1~10。

### 5.2 基础伤害计算

```
基础伤害 = (攻击值 - 敌防) × 技能威力
```

- **攻击值（物理）**: 角色 P_ATK（本体 + 装备，Demo 简化为单一值）
- **攻击值（属性）**: 角色 E_ATK（本体 + 装备，Demo 简化为单一值）
- **敌防**: 敌人的 P_DEF 或 E_DEF（无独立防御系数，直接减去）
- **技能威力**: Skill JSON 中的 `power` 字段（普攻=1.0，技能通常 1.0~2.0）

### 5.3 BUFF 乘区系统（5 个独立乘区）

基于浮玉人计算器，BUFF 系统分为 **5 个独立乘区**，区间乘法叠加：

```
BUFF总乘区 = 主动区 × 被动区 × 必杀区 × 支炎兽区 × 神兽区
```

每个乘区内含 3 个子维度（区内加算）：

| 乘区 | 子维度 | 说明 |
|------|--------|------|
| **主动区** | 白值(加攻/减防)、耐性、增伤 | 技能和支援施加的 Buff/Debuff |
| **被动区** | 白值、耐性、增伤 | 被动技能和装备效果（永久） |
| **必杀区** | 白值、耐性、增伤 | 必杀技专属加成 |
| **支炎兽区** | 白值、减防 | 支炎兽提供的加成 |
| **神兽区** | 增伤 | 神兽相关增伤 |

每个子维度计算: `1.0 + Σ(该维度内所有效果百分比)`
每个乘区 = 白值 × 耐性 × 增伤（各子维度乘法）

 *Demo 中主动区和被动区为核心实现，必杀区/支炎兽区/神兽区作为扩展预留（默认 ×1.0）*

### 5.4 通用补正

| 补正 | 值 | 说明 |
|------|-----|------|
| **弱点命中** | **×2.5** | 攻击命中敌人弱点属性时（非 Break 状态） |
| **Break 状态** | **×2.0** | 敌人处于 Break 状态时（无论是否命中弱点） |
| **暴击** | **×1.25** | 暴击触发时 |
| **非弱点** | ×1.0 | 普通命中（竞技场为 ×0.5，Demo 不实现） |

注意: 弱点和 Break 取较高者，不叠加。即 Break 中命中弱点取 max(2.5, 2.0) = ×2.5。

### 5.5 Grade 补正（简化实现）

原作中基于武器品级和敌人 Grade 计算补正系数（如 Grade 1/1  ×1.68）。
Demo 中给 Actor 添加 `grade` 字段，使用简化公式：

```
grade_multiplier = grade_base_table[attacker.grade] / grade_base_table[target.grade]
```

 *精确 Grade 表未公开，Demo 使用合理近似值，可在 battle_config.json 中配置*

### 5.6 BP Boost 在公式中的位置

Wiki 公式: `(1 + boost_modifier × boost_level)`
- `boost_modifier`: 每技能独立参数（0.8~1.0），存于 Skill JSON
- `boost_level`: 玩家选择的 Boost 等级（0~3）
- **对普通攻击**: BP Boost 增加 hit 数，每次 hit 独立计算完整伤害公式
- **对技能**: 上述公式作为独立乘区乘在基础伤害之后

### 5.7 暴击（Critical Hit）

- 暴击倍率: **×1.25**（默认）
- 暴击率受「会心」属性和相关 Buff 影响
- Demo: 固定暴击率 5%，暴击倍率 ×1.25

### 5.8 随机波动

- 随机乘数范围: **0.98 ~ 1.02**
- 若最终伤害 < 10，改为随机 1~10

### 5.9 示例计算

```
攻击者: P_ATK=300, Grade=1
敌人: P_DEF=100, Grade=1, 弱点含「剑」, Break 中
技能: 威力=1.5, boost_modifier=0.8
Boost等级: 2
主动区: 加攻+30%(白值), 无耐性/增伤
敌人: 减防+20%(主动区白值)
Grade补正: ×1.68

基础伤害 = (300 - 100) × 1.5 = 300
Boost = 1 + 0.8 × 2 = 2.6
主动区(攻击方) = (1+0.3) × 1.0 × 1.0 = 1.3
主动区(防御方) = (1+0.2) × 1.0 × 1.0 = 1.2
BUFF总乘区 = 1.3 × 1.2 × 1.0 × 1.0 × 1.0 = 1.56
通用补正 = max(2.5, 2.0) = ×2.5 (Break中命中弱点取高)
Grade补正 = ×1.68
暴击 = ×1.0 (未暴击)
随机 = ×1.0

最终伤害 = 300 × 2.6 × 1.56 × 2.5 × 1.68 × 1.0 × 1.0 = 5,109
```

---

## Topic 6: CotC 前后排（Front/Back Row）系统

### 6.1 基本结构

- 最多 **8 名角色**: **前排 4 人** + **后排 4 人**
- 只有**前排角色**参与战斗（行动、受击）
- 后排角色**不能行动也不会被攻击**

### 6.2 后排恢复

- 后排角色每回合自动恢复 **HP 和 SP**
- HP 恢复量: 约 **最大 HP 的 10%**（每回合）
- SP 恢复量: 约 **最大 SP 的 10%**（每回合）
- ⚠️ *精确恢复百分比在不同资料中有出入，10% 是社区常用近似值。Demo 中建议使用可配置的百分比参数*

### 6.3 前后排交替

- 玩家可在**指令选择阶段**将前排角色与后排角色交换
- 交换是**即时的**，换入的角色在**同一回合即可行动**
  - ⚠️ *关于换入角色是否能立即行动存在版本差异。CotC 的实际行为是: 换入的角色替换了原角色的行动位，使用换入角色执行本回合行动。Demo 建议采用此行为。*
- 被换到后排的角色从下回合开始享受后排恢复

### 6.4 自动替补（Auto-Substitution）

- 当前排角色**被击倒（HP 归零）**时，后排角色**自动**补入前排
- 自动补入的角色按后排队列顺序依次填补
- 如果后排也无存活角色，则前排位置空缺
- 自动补入的角色在**补入的当回合不能行动**（已经错过了行动阶段）

### 6.5 全员击倒判定

- 当**前排 + 后排**全部角色 HP 归零 → **战斗失败（Game Over）**
- 只要还有任何存活角色（前排或后排），战斗继续

---

## Topic 7: GUT（Godot Unit Test）框架

### 7.1 兼容性

- **GUT 9.x 系列完全兼容 Godot 4.x**（已确认）
- 最新版本: **GUT 9.6.0**，支持 Godot 4.6.x
- GUT 7.x 用于 Godot 3.x（本项目不适用）
- 安装方式: Godot Asset Library 或直接下载 `addons/gut` 目录
- 开源，MIT 许可证

### 7.2 基本测试模式

```gdscript
# test/unit/test_damage_calculator.gd
extends GutTest

var calculator: DamageCalculator

func before_each():
    calculator = autofree(DamageCalculator.new())

func test_base_physical_damage():
    var result = calculator.calculate_base_damage(300, 1.0, 100, 0.5)
    assert_eq(result, 250, "Base physical damage: ATK*power - DEF*def_factor")

func test_break_multiplier_applied():
    var damage = calculator.apply_break_multiplier(100, true)
    assert_eq(damage, 150, "Break should multiply damage by 1.5")

func test_minimum_damage_floor():
    var result = calculator.calculate_base_damage(10, 1.0, 999, 0.5)
    assert_ge(result, 1, "Damage should never be less than 1")
```

**核心功能**:
- `extends GutTest`: 所有测试脚本的基类
- `before_all` / `before_each` / `after_each` / `after_all`: 生命周期钩子
- `assert_eq`, `assert_ne`, `assert_gt`, `assert_lt`, `assert_ge`, `assert_le`, `assert_true`, `assert_false`: 丰富的断言
- `autofree()` / `autoqfree()`: 自动内存管理，测试结束后自动释放
- `assert_no_new_orphans()`: 检查内存泄漏
- Inner Test Classes: 用 `class TestXxx: extends GutTest` 分组测试
- `double()` / `partial_double()`: Mock/Spy/Stub 支持
- `stub(obj.method).to_return(value)`: 方法桩
- `assert_called(obj, 'method')`: 验证方法调用
- `use_parameters()`: 参数化测试
- `await wait_seconds(n)` / `await wait_for_signal(sig, timeout)`: 异步测试支持

### 7.3 测试组织建议

```
tests/
├── unit/
│   ├── test_damage_calculator.gd    # 纯计算逻辑
│   ├── test_bp_system.gd           # BP 增减规则
│   ├── test_weakness_system.gd     # 破盾/弱点判定
│   ├── test_buff_debuff_system.gd  # Buff 叠加/衰减
│   └── test_data_loader.gd        # JSON 加载/校验
└── integration/
    ├── test_battle_flow.gd         # 完整回合流程
    └── test_damage_pipeline.gd     # 伤害全链路
```

### 7.4 替代测试方案

若不使用 GUT，也可考虑:
- **GDScript 内置 `assert()`**: 简单但无测试报告、无框架支持
- **战斗日志人工校验**: 输出详细计算过程到日志，人工比对预期值（适合早期原型验证）
- **GdUnit4**: 另一个 Godot 4 测试框架（Asset Library 可用），功能类似 GUT
- **推荐: GUT 为主 + 战斗日志辅助**，兼顾自动化和可读性验证

---

## 研究置信度 & 不确定区域

| 主题 | 置信度 | 说明 |
|------|--------|------|
| Godot 4.x 架构最佳实践 | ✅ 高 | 来自 Godot 官方文档，权威可靠 |
| Break 触发条件 & 盾值减少规则 | ✅ 高 | 多个 Wiki 和社区一致 |
| Break 持续时间（跳过1回合） | ✅ 高 | 一致认可 |
| Break 伤害倍率 | ⚠️ 中 | 社区常见值有 1.5 和 2.0 两种说法。**建议默认 1.5，可配置** |
| BP 初始值 / 上限 / 回复规则 | ✅ 高 | 基础系列规则一致，1/5/+1 |
| BP Boost 对攻击/技能的效果 | ✅ 高 | hit 数增加和威力倍率为共识 |
| Buff/Debuff 乗区概念 | ✅ 高 | 日文社区深度解析文章一致 |
| Buff 叠加规则细节 | ⚠️ 中 | 基本规则明确，但特殊技能的叠加行为因技能而异 |
| 伤害公式基本结构 | ✅ 高 | 乗区乘法结构为共识 |
| 防御系数具体值 | ⚠️ 中 | 常见约 0.5，但精确值因分析方法而异。**建议 JSON 可配置** |
| 前后排 HP/SP 恢复量 | ⚠️ 中 | 约 10% 是常用近似值，精确值有出入 |
| 换入角色同回合行动 | ✅ 高 | CotC 允许换入角色替代行动 |
| GUT 兼容性 | ✅ 高 | 官方 README 明确 GUT 9.x → Godot 4.x |

---

## 对 Demo 实现的建议

1. **所有不确定数值均通过 JSON 配置**，使用社区常见的合理默认值
2. **Break 倍率默认 1.5**，但在 `data/battle_config.json` 中可调整
3. **伤害公式采用乗区架构**，每个乗区独立配置，便于扩展和调试
4. **BP 系统严格按 CotC 规则**: 初始 1、上限 5、消耗后下回合不回复
5. **Buff/Debuff 默认不叠加数值**（取最高值 + 刷新时间），特殊情况通过 JSON `stackable` 字段标记
6. **前后排采用 4+4 结构**，后排恢复量设为可配置百分比（默认 10%）
7. **使用 GUT 框架**编写单元测试，覆盖所有数值计算路径
8. **战斗日志输出完整伤害计算链路**（每个乗区的值、最终乘积），满足 FR-029 可追溯要求
