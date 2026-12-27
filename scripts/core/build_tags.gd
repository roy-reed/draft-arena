extends RefCounted
## 标签展示使用数据化计数口径；共鸣奖励与进化配方另行定稿。

const RulesS := preload("res://scripts/core/build_rules.gd")
const DEFAULT_RULES = preload("res://content/build_rules.tres")

const LABELS := {
	"bullet": "投射物", "boomerang": "回旋", "arc": "电弧", "melee": "近战",
	"crit": "暴击", "survival": "生存", "fury": "风险", "tempo": "节奏",
	"greed": "经济", "control": "控制", "blast": "爆炸",
}

static func card_labels(card: Dictionary) -> String:
	var labels := PackedStringArray()
	for tag in card.get("tags", []):
		var label: String = LABELS.get(String(tag), String(tag))
		if not labels.has(label):
			labels.append(label)
	return " / ".join(labels)

static func passive_counts(owned: Array, cards: Array, rules: Resource = DEFAULT_RULES) -> Dictionary:
	return rules.passive_counts(owned, cards)

static func passive_summary(owned: Array, cards: Array, rules: Resource = DEFAULT_RULES) -> String:
	var counts := passive_counts(owned, cards, rules)
	var parts := PackedStringArray()
	# 按标签表排序，选牌顺序不同也保持显示稳定。
	for tag in LABELS:
		if counts.has(tag):
			parts.append("%s×%d" % [LABELS[tag], counts[tag]])
	var mode := "按层" if rules.count_mode == RulesS.CountMode.PER_COPY else "按不同卡"
	return "被动标签（%s）：" % mode + ("、".join(parts) if not parts.is_empty() else "无")
