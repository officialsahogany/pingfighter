extends RefCounted

const MenuAudio := preload("res://scripts/audio/main_menu_audio_controller.gd")

# A restored map starts audio inside activation; restored combat starts it in
# the later stage loader. Both require activation AND successful playback before
# releasing the root menu player. This owner never starts/restarts any music.
var _owner: WeakRef
var _activated := false
var _started := false


func begin(owner: Object) -> void:
	cancel()
	if owner is Node and (owner as Node).is_inside_tree():
		_owner = weakref(owner)


func commit_activation() -> void:
	_activated = true
	_release_if_ready()


func playback_started() -> void:
	if _owner == null: return
	_started = true
	_release_if_ready()


func playback_stopped() -> void:
	_started = false


func cancel() -> void:
	_owner = null
	_activated = false
	_started = false


func _release_if_ready() -> void:
	if not _activated or not _started or _owner == null: return
	var owner := _owner.get_ref() as Node
	cancel() # Consume before freeing a player; later songs cannot reuse the handoff.
	if owner != null and owner.is_inside_tree():
		MenuAudio.release_preloaded_bgm_player(owner.get_tree())
