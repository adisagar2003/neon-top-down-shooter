class_name SoundBank
extends Resource
##
## Which files play for which event. One list per cue; the director picks a
## random entry and jitters the pitch so repeated shots and footsteps do not
## machine-gun the same waveform.
##
## Only the *content* lives here. Mix levels (how loud each cue sits against the
## others) stay as constants in audio_director.gd — they are a single global
## balance decision, not per-project content, and keeping them next to the
## playback code makes the mix readable in one place.
##

@export var laser: Array[AudioStream] = []
@export var enemy_hit: Array[AudioStream] = []
@export var enemy_death: Array[AudioStream] = []
@export var player_hurt: Array[AudioStream] = []
@export var dash: Array[AudioStream] = []
@export var footstep: Array[AudioStream] = []
@export var wave_start: Array[AudioStream] = []
@export var run_over: Array[AudioStream] = []
@export var ui_click: Array[AudioStream] = []

## Looped under everything as the city hum.
@export var ambience: AudioStream
