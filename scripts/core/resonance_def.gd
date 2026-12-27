extends Resource
## 阈值只描述进度；不隐含奖励叠加、战斗属性或进化条件。

@export var tag: StringName
@export var thresholds: Array[int] = []

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if String(tag).is_empty():
		errors.append("共鸣标签不能为空")
	if thresholds.is_empty():
		errors.append("共鸣阈值不能为空：" + String(tag))
	var previous := 0
	for threshold in thresholds:
		if threshold <= previous:
			errors.append("共鸣阈值必须为严格递增正整数：" + String(tag))
		previous = threshold
	return errors
