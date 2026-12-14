class_name MetaStore
extends RefCounted

const SAVE_PATH := "user://arc09_meta.cfg"
const MAX_META_LEVEL := 5

var best_wave := 0
var best_kills := 0
var total_runs := 0
var meta_data := 0
var muted := false
var selected_difficulty := "normal"
var best_wave_by_diff := {
    "normal": 0,
    "hard": 0,
    "overdrive": 0
}

var lv_energy := 0
var lv_damage := 0
var lv_core_hp := 0
var lv_emp_cd := 0

func load_data() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    best_wave  = int(cfg.get_value("records", "best_wave", 0))
    best_kills = int(cfg.get_value("records", "best_kills", 0))
    total_runs = int(cfg.get_value("records", "total_runs", 0))
    best_wave_by_diff["normal"]    = int(cfg.get_value("records", "best_normal", best_wave))
    best_wave_by_diff["hard"]      = int(cfg.get_value("records", "best_hard", 0))
    best_wave_by_diff["overdrive"] = int(cfg.get_value("records", "best_overdrive", 0))

    meta_data  = int(cfg.get_value("meta", "data", 0))
    muted      = bool(cfg.get_value("settings", "muted", false))
    var saved_diff := String(cfg.get_value("settings", "difficulty", "normal"))
    selected_difficulty = saved_diff if best_wave_by_diff.has(saved_diff) else "normal"

    lv_energy  = int(cfg.get_value("meta", "lv_energy", 0))
    lv_damage  = int(cfg.get_value("meta", "lv_damage", 0))
    lv_core_hp = int(cfg.get_value("meta", "lv_core_hp", 0))
    lv_emp_cd  = int(cfg.get_value("meta", "lv_emp_cd", 0))

func save_data() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("records", "best_wave", best_wave)
    cfg.set_value("records", "best_kills", best_kills)
    cfg.set_value("records", "total_runs", total_runs)
    cfg.set_value("records", "best_normal", int(best_wave_by_diff.get("normal", 0)))
    cfg.set_value("records", "best_hard", int(best_wave_by_diff.get("hard", 0)))
    cfg.set_value("records", "best_overdrive", int(best_wave_by_diff.get("overdrive", 0)))

    cfg.set_value("meta", "data", meta_data)
    cfg.set_value("settings", "muted", muted)
    cfg.set_value("settings", "difficulty", selected_difficulty)

    cfg.set_value("meta", "lv_energy", lv_energy)
    cfg.set_value("meta", "lv_damage", lv_damage)
    cfg.set_value("meta", "lv_core_hp", lv_core_hp)
    cfg.set_value("meta", "lv_emp_cd", lv_emp_cd)
    cfg.save(SAVE_PATH)

func get_diff_best_wave(diff_key: String) -> int:
    return int(best_wave_by_diff.get(diff_key, 0))

func update_wave_record(reached_wave: int, kills: int, diff_key: String) -> void:
    if reached_wave > best_wave:
        best_wave = reached_wave
    if kills > best_kills:
        best_kills = kills
    if reached_wave > get_diff_best_wave(diff_key):
        best_wave_by_diff[diff_key] = reached_wave
    save_data()

func record_run(reached_wave: int, kills: int, reward_mult: float = 1.0, diff_key: String = "normal") -> Dictionary:
    total_runs += 1
    var is_new_best := reached_wave > get_diff_best_wave(diff_key)
    if reached_wave > best_wave:
        best_wave = reached_wave
    if kills > best_kills:
        best_kills = kills
    if is_new_best:
        best_wave_by_diff[diff_key] = reached_wave

    var earned := 0
    if reached_wave > 0 or kills > 0:
        var base_earned := maxi(2, reached_wave * 2 + int(kills / 12))
        earned = maxi(2, int(round(float(base_earned) * reward_mult)))
    meta_data += earned
    save_data()
    return {"earned": earned, "new_best": is_new_best}

func get_level(key: String) -> int:
    match key:
        "energy":  return lv_energy
        "damage":  return lv_damage
        "core_hp": return lv_core_hp
        "emp_cd":  return lv_emp_cd
    return 0

func get_cost(key: String) -> int:
    return 6 + get_level(key) * 6

func buy_upgrade(key: String) -> bool:
    var lv := get_level(key)
    if lv >= MAX_META_LEVEL:
        return false
    var cost := get_cost(key)
    if meta_data < cost:
        return false
    meta_data -= cost
    match key:
        "energy":  lv_energy += 1
        "damage":  lv_damage += 1
        "core_hp": lv_core_hp += 1
        "emp_cd":  lv_emp_cd += 1
    save_data()
    return true