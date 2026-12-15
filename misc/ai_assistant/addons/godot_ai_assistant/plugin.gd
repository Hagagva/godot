@tool
extends EditorPlugin

const AssistantDock = preload("assistant_dock.gd")

var assistant_dock: Control


func _enter_tree() -> void:
	assistant_dock = AssistantDock.new()
	add_control_to_dock(EditorPlugin.DOCK_SLOT_RIGHT_UL, assistant_dock)


func _exit_tree() -> void:
	remove_control_from_docks(assistant_dock)
	assistant_dock.queue_free()
