extends Control

signal fade_complete

var fade_overlay: ColorRect
var sleep_text: Label

func _ready():
	# Create the black overlay
	fade_overlay = ColorRect.new()
	fade_overlay.color = Color.BLACK
	fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade_overlay)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# Create sleep message
	sleep_text = Label.new()
	sleep_text.text = _resting_line()
	sleep_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sleep_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sleep_text.add_theme_font_size_override("font_size", 24)
	sleep_text.add_theme_color_override("font_color", Color.WHITE)
	sleep_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sleep_text)
	
	# Start invisible
	modulate.a = 0.0
	visible = false

func start_sleep_fade():
	"""Begin the sleep transition"""
	visible = true
	sleep_text.text = _resting_line()   # Story 5.1: the guild's name, as it is tonight
	
	var tween = create_tween()

	tween.tween_property(self, "modulate:a", 1.0, 0.5)   # Fade TO black
	tween.tween_interval(1.0)                              # Hold black
	tween.tween_property(self, "modulate:a", 0.0, 0.5)    # Fade back
	
	# Complete
	tween.tween_callback(complete_fade)

func complete_fade():
	visible = false
	fade_complete.emit()


## "Resting at <the guild's name>..." (Story 5.1).
func _resting_line() -> String:
	return "Resting at %s..." % GameManager.guild_display_name()
