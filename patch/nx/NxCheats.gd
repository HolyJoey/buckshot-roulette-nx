extends Node
# Cheats for the port menu's (+) CHEATS tab. Each one works on the running table (RoundManager / ItemManager of the
# game) and returns a message for the menu to show. Loaded by NxMenu.gd.

const ITEMS := ["handsaw", "magnifying glass", "beer", "cigarettes", "handcuffs", "expired medicine", "burner phone", "adrenaline", "inverter"]

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

func _find(n: Node, cls: String) -> Node:
	if n.get_script() and n.get_script().resource_path.get_file() == cls + ".gd":
		return n
	for ch in n.get_children():
		var r := _find(ch, cls)
		if r:
			return r
	return null

func _round_manager() -> Node:
	var scene := get_tree().current_scene
	return _find(scene, "RoundManager") if scene else null

func health(player: bool) -> String:
	var rm := _round_manager()
	if rm == null or rm.roundArray.is_empty():
		return "Only works at the table."
	if player:
		rm.health_player = rm.roundArray[rm.currentRound].startingHealth
	else:
		rm.health_opponent = 1
	rm.healthCounter.UpdateDisplay()
	return "Health: you %d, dealer %d." % [rm.health_player, rm.health_opponent]

func next_shell(kind: String) -> String:
	var rm := _round_manager()
	if rm == null or rm.shellSpawner.sequenceArray.is_empty():
		return "No shell in the shotgun."
	rm.shellSpawner.sequenceArray[0] = kind
	return "Next shell is now %s." % kind

func double_damage() -> String:
	var rm := _round_manager()
	if rm == null:
		return "Only works at the table."
	rm.barrelSawedOff = true
	rm.currentShotgunDamage = 2
	return "Next shot does 2 damage."

func cuff_dealer() -> String:
	var rm := _round_manager()
	if rm == null or rm.dealerAI == null:
		return "Only works at the table."
	if rm.dealerCuffed:
		return "The dealer is already cuffed."
	rm.animator_dealerHands.play("dealer get handcuffed")
	rm.dealerCuffed = true
	rm.dealerAI.dealerAboutToBreakFree = false
	return "Dealer cuffed: he skips his next turn."

func all_shells(kind: String) -> String:
	var rm := _round_manager()
	if rm == null or rm.shellSpawner.sequenceArray.is_empty():
		return "No shell in the shotgun."
	for i in rm.shellSpawner.sequenceArray.size():
		rm.shellSpawner.sequenceArray[i] = kind
	return "All %d shells are now %s." % [rm.shellSpawner.sequenceArray.size(), kind]

# Puts an item straight onto a free slot of the player's grid, the way ItemManager.GrabItem + PlaceDownItem do.
func spawn(item: String, count: int) -> String:
	var rm := _round_manager()
	var im = rm.itemManager if rm else null
	if im == null or im.instanceArray.is_empty():
		return "Only works at the table."
	var placed := 0
	for n in count:
		var slot := -1
		for g in im.gridOccupiedArray.size():
			if !im.gridOccupiedArray[g]:
				slot = g
				break
		if slot < 0:
			break
		var iname: String = item if item != "" else ITEMS[randi() % ITEMS.size()]
		var res = null
		for r in im.instanceArray:
			if r.itemName == iname:
				res = r
				break
		if res == null:
			return "Unknown item: %s" % iname
		var inst: Node3D = res.instance.instantiate()
		im.itemSpawnParent.add_child(inst)
		var indicator = inst.get_child(0)
		var interaction = inst.get_child(1)
		im.items_dynamicIndicatorArray.append(indicator)
		im.items_dynamicInteractionArray.append(interaction)
		indicator.locationInDynamicArray = im.items_dynamicIndicatorArray.size() - 1
		for a in im.amounts.array_amounts:
			if a.itemName == iname:
				a.amount_player += 1
				break
		im.numberOfOccupiedGrids += 1
		im.gridOccupiedArray[slot] = true
		if iname == "cigarettes":
			im.numberOfCigs_player += 1
		inst.transform.origin = im.gridParentArray[slot].transform.origin + res.pos_offset
		inst.rotation_degrees = im.gridParentArray[slot].rotation_degrees + res.rot_offset
		interaction.isPlayerSide = true
		indicator.dealerGridIndex = slot + 8
		interaction.itemGridIndex = slot
		for ch in inst.get_children():
			if ch is StaticBody3D:
				ch.get_child(0).disabled = false
		placed += 1
	return ("Placed %d item(s)." % placed) if placed > 0 else "No free slot on your side."

func shells_text() -> String:
	var rm := _round_manager()
	if rm == null or rm.shellSpawner.sequenceArray.is_empty():
		return ""
	var seq: Array = rm.shellSpawner.sequenceArray
	var parts := []
	for i in seq.size():
		var t: String = "LIVE" if seq[i] == "live" else "blank"
		parts.append("[%s]" % t if i == 0 else t)
	return "Shells: " + "  ".join(parts)
