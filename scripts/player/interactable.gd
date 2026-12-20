class_name Interactable
extends Area3D

## Reusable interaction contract for world objects (NPCs, chests, doors, shrines, etc.).
## Dialogue, quests, loot, and trading belong in later phases.

signal interacted(interactor: Node)

@export var interaction_prompt: String = "Interact"
@export var enabled: bool = true


func can_interact(_interactor: Node) -> bool:
	return enabled and is_inside_tree()


func get_interaction_prompt() -> String:
	return interaction_prompt


func interact(interactor: Node) -> bool:
	if not can_interact(interactor):
		return false
	interacted.emit(interactor)
	return true
