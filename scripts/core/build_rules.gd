extends Resource
## 只求值，不修改玩家；奖励及进化配方定稿后由调用方消费快照。

const ResonanceS := preload("res://scripts/core/resonance_def.gd")

enum CountMode { PER_COPY, PER_CARD }

@export var count_mode: CountMode = CountMode.PER_COPY
## 正式内容留空；每项为 tag + 严格递增的正整数 thresholds。
@export var resonances: Array[Resource] = []

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if count_mode not in [CountMode.PER_COPY, CountMode.PER_CARD]:
		errors.append("未知标签计数模式")
	var seen := {}
	for rule in resonances:
		if not rule is ResonanceS:
			errors.append("无效共鸣配置")
			continue
		errors.append_array(rule.validation_errors())
		if seen.has(rule.tag):
			errors.append("重复共鸣标签：" + String(rule.tag))
		seen[rule.tag] = true
	return errors

func passive_counts(owned: Array, cards: Array) -> Dictionary:
	var by_id := {}
	for card in cards:
		if card.get("kind", "") == "passive":
			by_id[String(card["id"])] = card
	var counts := {}
	var seen := {}
	for raw_id in owned:
		var id := String(raw_id)
		if count_mode == CountMode.PER_CARD and seen.has(id):
			continue
		seen[id] = true
		var unique := {}
		for tag in by_id.get(id, {}).get("tags", []):
			if not String(tag).is_empty():
				unique[String(tag)] = true
		for tag in unique:
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts

func evaluate(owned: Array, cards: Array) -> Dictionary:
	var errors := validation_errors()
	# 无效规则整体拒绝，避免展示一部分奖励为已激活。
	if not errors.is_empty():
		return {"counts": {}, "resonances": [], "errors": errors}
	var counts := passive_counts(owned, cards)
	var states := []
	for rule in resonances:
		var count := int(counts.get(String(rule.tag), 0))
		var reached: Array[int] = []
		var next_threshold := 0
		for threshold in rule.thresholds:
			if count >= threshold:
				reached.append(threshold)
			elif next_threshold == 0:
				next_threshold = threshold
		states.append({"tag": String(rule.tag), "count": count,
			"reached": reached, "next_threshold": next_threshold})
	return {"counts": counts, "resonances": states, "errors": errors}
