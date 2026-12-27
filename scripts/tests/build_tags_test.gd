extends SceneTree

const RulesS := preload("res://scripts/core/build_rules.gd")
const ResonanceS := preload("res://scripts/core/resonance_def.gd")

const TagsS := preload("res://scripts/core/build_tags.gd")
const CardsS := preload("res://scripts/cards.gd")
const PlayerS := preload("res://scripts/player.gd")
const UIS := preload("res://scripts/ui.gd")

var failures := PackedStringArray()

func _init() -> void:
	_run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _run() -> void:
	_test_rules()
	var cards := CardsS.all_cards()
	expect(TagsS.passive_summary([], cards) == "被动标签（按层）：无", "空构筑无标签")
	var owned := ["p_fang", "p_ammo_belt", "p_fang", "missing", "u_dragon_2"]
	expect(TagsS.passive_counts(owned, cards) == {"survival": 2, "tempo": 1}, "重复被动计层，未知牌和武器升级不计")
	expect(TagsS.passive_summary(owned, cards) == "被动标签（按层）：生存×2、节奏×1", "固定顺序中文展示")
	owned.reverse()
	expect(TagsS.passive_summary(owned, cards) == "被动标签（按层）：生存×2、节奏×1", "选取顺序不影响展示")
	var custom := [{"id": "test", "kind": "passive", "tags": PackedStringArray(["crit", "crit", "survival"])}]
	expect(TagsS.passive_counts(["test", "test"], custom) == {"crit": 2, "survival": 2}, "多标签每层分别计数，单卡去重")
	expect(TagsS.card_labels(custom[0]) == "暴击 / 生存", "卡片显示多标签")
	expect(TagsS.card_labels({}).is_empty(), "兼容无标签旧字典")
	var p := PlayerS.new()
	p.active = false
	root.add_child(p)
	p.owned_passives = ["p_fang", "p_fang", "p_ammo_belt"]
	var before := p.damage_mult
	var ui := UIS.new()
	root.add_child(ui)
	ui.update_stats(p.combat_summary())
	for label in [ui.stats_label, ui.draft_stats, ui.pause_stats]:
		expect(label.text.contains("被动标签（按层）：生存×2、节奏×1"), "三个属性入口均展示标签")
	ui.show_draft([CardsS.get_card("p_fang"), CardsS.get_card("p_ammo_belt"), CardsS.get_card("u_dragon_2")], func(_i): pass)
	expect(ui.draft_buttons[0].text.contains("[生存]"), "被动选项显示标签")
	expect(ui.draft_buttons[2].text.contains("[投射物]"), "武器选项显示标签")
	expect(p.damage_mult == before and p.owned_passives.size() == 3, "展示不改变属性或已选牌")
	ui.free()
	p.free()
	if failures.is_empty():
		print("BUILD_TAGS_OK")
		quit(0)
	else:
		for failure in failures:
			push_error("BUILD_TAGS_FAIL: " + failure)
		quit(1)

func _test_rules() -> void:
	var rules := RulesS.new()
	var resonance := ResonanceS.new()
	resonance.tag = &"crit"
	# 以下为边界测试夹具，不是正式玩法配置。
	resonance.thresholds = [2, 4, 6]
	rules.resonances = [resonance]
	var cards := [
		{"id": "a", "kind": "passive", "tags": ["crit", "crit", "survival", ""]},
		{"id": "b", "kind": "passive", "tags": ["crit"]},
		{"id": "upgrade", "kind": "weapon", "tags": ["crit"]},
	]
	for n in range(8):
		var owned: Array = []
		owned.resize(n)
		owned.fill("a")
		owned.append_array(["missing", "upgrade"])
		var before := owned.duplicate(true)
		var snapshot := rules.evaluate(owned, cards)
		expect(snapshot.errors.is_empty(), "有效配置可求值")
		var state: Dictionary = snapshot.resonances[0]
		var reached: Array[int] = []
		for threshold in [2, 4, 6]:
			if n >= threshold:
				reached.append(threshold)
		expect(state.reached == reached and state.count == n, "阈值边界 %d" % n)
		var next_threshold := 2 if n < 2 else (4 if n < 4 else (6 if n < 6 else 0))
		expect(state.next_threshold == next_threshold, "下一阈值 %d" % n)
		expect(snapshot == rules.evaluate(owned, cards) and owned == before, "重复求值无副作用")
	var owned := ["a", "a", "b", "upgrade", "missing"]
	rules.count_mode = RulesS.CountMode.PER_CARD
	expect(rules.evaluate(owned, cards).counts == {"crit": 2, "survival": 1}, "不同被动计数模式")
	expect(TagsS.passive_summary(owned, cards, rules) == "被动标签（按不同卡）：暴击×2、生存×1", "展示跟随配置口径")
	rules.count_mode = RulesS.CountMode.PER_COPY
	expect(rules.evaluate(owned, cards).counts == {"crit": 3, "survival": 2}, "按层模式与多标签去重")
	var snapshot := rules.evaluate(owned, cards)
	snapshot.counts["crit"] = 99
	snapshot.resonances[0].reached.clear()
	expect(rules.evaluate(owned, cards).resonances[0].reached == [2], "修改快照不污染后续求值")
	for invalid in [[0], [-1, 2], [2, 2], [4, 2], []]:
		resonance.thresholds.assign(invalid)
		var result := rules.evaluate(owned, cards)
		expect(not result.errors.is_empty() and result.resonances.is_empty(), "拒绝非法阈值")
	resonance.thresholds = [2]
	resonance.tag = &""
	expect(not rules.validation_errors().is_empty(), "拒绝空标签")
	resonance.tag = &"crit"
	rules.resonances = [resonance, resonance]
	expect(not rules.validation_errors().is_empty(), "拒绝重复标签配置")
	for invalid_resource in [null, Resource.new()]:
		rules.resonances = [invalid_resource]
		expect(not rules.validation_errors().is_empty(), "拒绝空或错误类型资源")
	rules.resonances = []
	expect(rules.evaluate(owned, cards).resonances.is_empty(), "空规则不发明共鸣")
	var production = load("res://content/build_rules.tres")
	expect(production.validation_errors().is_empty(), "正式计数配置有效")
	expect(production.resonances.is_empty(), "正式共鸣尚未启用")
