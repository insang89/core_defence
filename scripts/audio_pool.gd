class_name AudioPool
extends Node

const POOL_SIZE := 14
const MIN_INTERVAL_MS := 45
const BGM_AMBIENT_GAIN := 0.28
const BGM_COMBAT_GAIN := 0.26

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _cursor := 0
var _last_played_ms: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _bgm_ambient: AudioStreamPlayer
var _bgm_combat: AudioStreamPlayer
var _combat_mode := false
var _bgm_blend := 0.0

func _ready() -> void:
    _rng.randomize()
    for _i in range(POOL_SIZE):
        var player := AudioStreamPlayer.new()
        add_child(player)
        _players.append(player)

    _bgm_ambient = AudioStreamPlayer.new()
    _bgm_combat = AudioStreamPlayer.new()
    add_child(_bgm_ambient)
    add_child(_bgm_combat)

func setup_bgm(ambient_stream: AudioStream, combat_stream: AudioStream) -> void:
    _bgm_ambient.stream = _make_loop_stream(ambient_stream)
    _bgm_combat.stream = _make_loop_stream(combat_stream)
    _apply_bgm_volumes()
    if _bgm_ambient.stream != null:
        _bgm_ambient.play()
        _bgm_ambient.stream_paused = muted
    if _bgm_combat.stream != null:
        _bgm_combat.play()
        _bgm_combat.stream_paused = muted

func _make_loop_stream(stream: AudioStream) -> AudioStream:
    if stream is AudioStreamWAV:
        var wav := stream.duplicate() as AudioStreamWAV
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.data.size() / 2)
        return wav
    return stream

func set_combat_mode(in_combat: bool) -> void:
    _combat_mode = in_combat

func set_muted(value: bool) -> void:
    muted = value
    if _bgm_ambient != null:
        _bgm_ambient.stream_paused = muted
    if _bgm_combat != null:
        _bgm_combat.stream_paused = muted
    if muted:
        for player in _players:
            player.stop()

func _process(delta: float) -> void:
    var target := 1.0 if _combat_mode else 0.0
    if not is_equal_approx(_bgm_blend, target):
        _bgm_blend = move_toward(_bgm_blend, target, delta * 1.2)
        _apply_bgm_volumes()

func _apply_bgm_volumes() -> void:
    if _bgm_ambient == null or _bgm_combat == null:
        return
    var amb_gain := maxf(0.0001, (1.0 - _bgm_blend) * BGM_AMBIENT_GAIN)
    var cmb_gain := maxf(0.0001, _bgm_blend * BGM_COMBAT_GAIN)
    _bgm_ambient.volume_db = linear_to_db(amb_gain)
    _bgm_combat.volume_db = linear_to_db(cmb_gain)

func play(stream: AudioStream, volume_db: float = -12.0) -> void:
    if muted or stream == null or _players.is_empty():
        return
    var now := Time.get_ticks_msec()
    var key := stream.resource_path
    if now - int(_last_played_ms.get(key, 0)) < MIN_INTERVAL_MS:
        return
    _last_played_ms[key] = now

    var player: AudioStreamPlayer = _get_available_player()
    player.stream = stream
    player.volume_db = volume_db
    player.pitch_scale = _rng.randf_range(0.94, 1.06)
    player.play()

func _get_available_player() -> AudioStreamPlayer:
    for player in _players:
        if not player.playing:
            return player
    var recycled := _players[_cursor]
    _cursor = (_cursor + 1) % _players.size()
    return recycled