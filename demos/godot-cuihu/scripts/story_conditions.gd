class_name StoryConditions
extends RefCounted

## 剧情条件：演出（cutscenes.json）和门派内容（sect_content.json）里写的 "cond" 都在这里判断。
## 一条条件是一个字符串，写成数组就要全部成立；前面加 "!" 取反。
## - "flag:<旗标>" 或 "flag:<旗标>=<值>"，"silver:50" 银两够，"morality:10" 善恶够
## - "visited:<地图 id>" 去过那张图
## - 别的系统用 register 接自己的前缀，例如门派的 "sect:wudang:arena"

var _gs: GameStateStore
var _handlers: Dictionary = {} # 前缀 -> Callable(去掉前缀的部分) -> bool


func _init(gs: GameStateStore) -> void:
	_gs = gs


func register(prefix: String, cb: Callable) -> void:
	_handlers[prefix] = cb


func test(cond: Variant) -> bool:
	if cond is Array:
		return (cond as Array).all(func(c: Variant) -> bool: return test(c))
	var c := str(cond)
	if c.begins_with("!"):
		return not test(c.substr(1))
	var prefix := c.get_slice(":", 0)
	var rest := c.substr(prefix.length() + 1)
	match prefix:
		"flag":
			var eq := rest.find("=")
			if eq >= 0:
				var v: Variant = _gs.get_flag(rest.substr(0, eq), "")
				if v is float and is_equal_approx(v, roundf(v)): # 存档读回来的整数是浮点
					v = int(v)
				return str(v) == rest.substr(eq + 1)
			return true if _gs.get_flag(rest, false) else false # 旗标可能是数或字符串，bool() 转不了
		"silver":
			return _gs.silver >= int(rest)
		"morality":
			return _gs.morality >= int(rest)
	return _handlers.has(prefix) and bool((_handlers[prefix] as Callable).call(rest))


## 写错前缀的条件永远不成立，剧情就卡住了，门禁要抓出来
func check_syntax(cond: Variant) -> String:
	for c: Variant in (cond as Array if cond is Array else [cond]):
		var prefix := str(c).trim_prefix("!").get_slice(":", 0)
		if not str(c).contains(":") or not (prefix in ["flag", "silver", "morality"] or _handlers.has(prefix)):
			return "认不出条件 %s" % str(c)
		if _handlers.has(prefix) and _handlers.has(prefix + "?"):
			var err := str((_handlers[prefix + "?"] as Callable).call(str(c).trim_prefix("!").substr(prefix.length() + 1)))
			if err != "":
				return err
	return ""
