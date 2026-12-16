class_name BylineUIAudit
extends RefCounted

## Bounds checks for real instantiated Controls. Items inside a ScrollContainer
## are allowed to extend beyond the viewport because the player can scroll.


static func violations(root: Control) -> Array:
	var result: Array = []
	var viewport_size := root.get_viewport().get_visible_rect().size
	for raw_node in root.find_children("*", "Control", true, false):
		var node: Control = raw_node
		if not node.is_visible_in_tree():
			continue
		if not (node is Button or node is Label):
			continue
		if node is Label and str(node.text).strip_edges().is_empty():
			continue
		if _inside_scroll(node, root):
			continue
		var rect := node.get_global_rect()
		if rect.size.x < 8.0 or rect.size.y < 8.0:
			result.append("%s '%s' has invalid size %s" % [node.get_class(), _text(node), str(rect.size)])
		elif rect.position.x < -2.0 or rect.position.y < -2.0 \
				or rect.end.x > viewport_size.x + 2.0 or rect.end.y > viewport_size.y + 2.0:
			result.append("%s '%s' is outside viewport: %s" % [node.get_class(), _text(node), str(rect)])
		if result.size() >= 12:
			break
	return result


static func _inside_scroll(node: Node, root: Node) -> bool:
	var current := node.get_parent()
	while current != null and current != root:
		if current is ScrollContainer:
			return true
		current = current.get_parent()
	return false


static func _text(node: Control) -> String:
	if node is Button:
		return str(node.text).left(36)
	if node is Label:
		return str(node.text).left(36)
	return node.name
