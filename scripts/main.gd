extends Node2D

static var skip_title_once := false

var rng := RandomNumberGenerator.new()
var audio_pool: AudioPool
var meta := MetaStore.new()
var ui_font: Font
var display_font: Font

var slots: Array[Vector2] = []
var slot_neighbors: Array = []
var synergy_links: Array[Dictionary] = []
var stars: Array[Dictionary] = []
var dust_motes: Array[Dictionary] = []
var towers: Dictionary = {}
var enemies: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var gravity_wells: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var damage_texts: Array[Dictionary] = []

var selected_build_type := "sentry"
var selected_slot := -1
var drag_candidate_slot := -1
var dragging_slot := -1
var drag_start_pos := Vector2.ZERO
var drag_mouse_pos := Vector2.ZERO
const DRAG_THRESHOLD := 10.0
const MAX_PARTICLES := 240

var difficulty := "normal"
var energy := GameData.START_ENERGY
var max_core_hp := GameData.MAX_CORE_HP
var core_hp := GameData.MAX_CORE_HP
var wave := 0
var wave_active := false
var spawn_queue: Array[Dictionary] = []
var spawn_timer := 0.0
var wave_pattern_name := "대기 중"
var current_field_log := "[ASTRAL AEGIS // 09] 궤도 위성 드론 & 3중 방어망(36노드) 정상 가동 중."
var game_over := false
var victory_achieved := false
var victory_screen_open := false
var endless_mode := false
var last_run_earned := 0
var last_run_new_best := false
var last_victory_bonus := GameData.VICTORY_META_BONUS

# 우주 이상현상 상태
var next_anomaly_wave := 3
var upcoming_anomaly_id := ""
var active_anomaly_id := ""
var anomaly_emp_timer := 0.0

var title_screen_open := true
var card_select_open := false
var meta_lab_open := false
var codex_open := false
var card_choices: Array[Dictionary] = []
var card_rerolls_used := 0
var global_dmg_mult := 1.0
var global_rate_mult := 1.0
var global_range_mult := 1.0
var global_kb_mult := 1.0
var bonus_crit_chance := 0.0
var bonus_crit_mult := 0.0
var bonus_kill_energy := 0

var core_repairs_used := 0
var overdrive_active := false
var overdrive_uses := 0

var emp_cooldown := GameData.EMP_BASE_COOLDOWN
var emp_cooldown_left := 0.0
var emp_radius := GameData.EMP_BASE_RADIUS
var emp_damage := GameData.EMP_BASE_DAMAGE
var emp_knockback := GameData.EMP_BASE_KNOCKBACK
var emp_stun := GameData.EMP_BASE_STUN
var emp_flash := 0.0

var drone_count := 1
var drone_orbit_angle := 0.0
var drone_dmg_mult := 1.0
var drone_speed_mult := 1.0
var drone_cooldowns: Array[float] = [0.0]
var total_intercepts := 0

var shake_trauma := 0.0
var shake_offset := Vector2.ZERO
var boss_hp_trail := 1.0

var game_speed := 1
var paused := false
var total_kills := 0
var total_damage_dealt := 0.0
var visual_clock := 0.0
var core_hit_flash := 0.0
var notice_text := ""
var notice_timer := 0.0

func _ready() -> void:
    rng.randomize()
    _setup_fonts()
    meta.load_data()
    difficulty = meta.selected_difficulty
    _apply_initial_meta_bonuses()
    audio_pool = AudioPool.new()
    add_child(audio_pool)
    audio_pool.set_muted(meta.muted)
    audio_pool.setup_bgm(GameData.BGM_AMBIENT, GameData.BGM_COMBAT)
    _build_slots()
    _build_space_backdrop()
    _sync_drone_cooldowns()
    _pick_upcoming_anomaly()
    if skip_title_once:
        title_screen_open = false
        skip_title_once = false
    var d := _diff_def()
    _set_notice("[%s] 난이도 대기 중 · 3~4웨이브마다 랜덤 우주 이상현상이 발생합니다." % String(d["name"]), 6.0)
    queue_redraw()

func _pick_upcoming_anomaly() -> void:
    var cands: Array[String] = []
    for k in GameData.ANOMALY_ORDER:
        if String(k) != active_anomaly_id:
            cands.append(String(k))
    if cands.is_empty():
        upcoming_anomaly_id = "solar_wind"
    else:
        upcoming_anomaly_id = cands[rng.randi_range(0, cands.size() - 1)]

func _diff_def() -> Dictionary:
    return GameData.DIFFICULTIES.get(difficulty, GameData.DIFFICULTIES["normal"])

func _select_difficulty(diff_key: String) -> void:
    if not GameData.DIFFICULTIES.has(diff_key):
        return
    difficulty = diff_key
    meta.selected_difficulty = diff_key
    meta.save_data()
    audio_pool.play(GameData.SFX["place"], -12.0)
    var d := _diff_def()
    _set_notice("난이도 선택: [%s] — %s" % [String(d["name"]), String(d["desc"])], 3.2)

func _sync_drone_cooldowns() -> void:
    while drone_cooldowns.size() < drone_count:
        drone_cooldowns.append(0.0)
    while drone_cooldowns.size() > drone_count:
        drone_cooldowns.pop_back()

func _drone_position(index: int) -> Vector2:
    var angle := drone_orbit_angle + TAU * float(index) / float(maxi(1, drone_count))
    return GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.DRONE_ORBIT_RADIUS

func _setup_fonts() -> void:
    if ResourceLoader.exists(GameData.CUSTOM_FONT_PATH):
        var loaded := load(GameData.CUSTOM_FONT_PATH) as Font
        if loaded != null:
            ui_font = loaded
            display_font = loaded
            return

    var body := SystemFont.new()
    body.font_names = PackedStringArray([
        "Pretendard", "SUIT", "Noto Sans KR", "Noto Sans CJK KR",
        "Malgun Gothic", "Apple SD Gothic Neo", "Segoe UI", "sans-serif"
    ])
    body.font_weight = 500
    body.antialiasing = TextServer.FONT_ANTIALIASING_LCD
    ui_font = body

    var heading := SystemFont.new()
    heading.font_names = PackedStringArray([
        "Pretendard SemiBold", "Pretendard", "Bahnschrift", "Segoe UI Variable Display",
        "Segoe UI Semibold", "Noto Sans KR", "Malgun Gothic", "sans-serif"
    ])
    heading.font_weight = 700
    heading.antialiasing = TextServer.FONT_ANTIALIASING_LCD
    display_font = heading

func _format_int(value: int) -> String:
    var s := str(absi(value))
    var out := ""
    var n := s.length()
    for i in range(n):
        if i > 0 and (n - i) % 3 == 0:
            out += ","
        out += s[i]
    return ("-" + out) if value < 0 else out

func _get_mvp_tower() -> Dictionary:
    var best_name := "없음"
    var best_dmg := -1.0
    var best_level := 0
    for slot_idx in towers.keys():
        var t: Dictionary = towers[slot_idx]
        var d := float(t.get("total_damage", 0.0))
        if d > best_dmg:
            best_dmg = d
            best_name = _tower_display_name(t)
            best_level = int(t["level"])
    return {"name": best_name, "damage": maxf(0.0, best_dmg), "level": best_level}

func _build_space_backdrop() -> void:
    stars.clear()
    for _i in range(110):
        var tint_roll := rng.randf()
        var col := Color("bfe6ff") if tint_roll < 0.6 else (Color("d7c2ff") if tint_roll < 0.85 else Color("ffe8b8"))
        stars.append({
            "pos": Vector2(rng.randf_range(0.0, float(GameData.SCREEN_WIDTH)), rng.randf_range(0.0, float(GameData.SCREEN_HEIGHT))),
            "size": rng.randf_range(0.9, 2.2),
            "phase": rng.randf_range(0.0, TAU),
            "speed": rng.randf_range(0.8, 2.1),
            "color": col
        })
    dust_motes.clear()
    for _i in range(28):
        dust_motes.append({
            "x": rng.randf_range(0.0, float(GameData.SCREEN_WIDTH)),
            "y": rng.randf_range(0.0, float(GameData.SCREEN_HEIGHT)),
            "vx": rng.randf_range(4.0, 12.0),
            "vy": rng.randf_range(-3.0, 4.0),
            "size": rng.randf_range(1.2, 2.4),
            "phase": rng.randf_range(0.0, TAU)
        })

func _add_shake(amount: float) -> void:
    shake_trauma = minf(1.0, shake_trauma + amount)

func _spawn_particles(
    pos: Vector2,
    count: int,
    color: Color,
    speed_min: float,
    speed_max: float,
    size_min: float,
    size_max: float,
    life_min: float,
    life_max: float,
    dir_hint: Vector2 = Vector2.ZERO,
    spread: float = TAU
) -> void:
    for _i in range(count):
        if particles.size() >= MAX_PARTICLES:
            particles.pop_front()
        var angle := rng.randf_range(0.0, TAU)
        if dir_hint != Vector2.ZERO:
            angle = dir_hint.angle() + rng.randf_range(-spread * 0.5, spread * 0.5)
        var spd := rng.randf_range(speed_min, speed_max)
        particles.append({
            "pos": pos,
            "vel": Vector2.from_angle(angle) * spd,
            "size": rng.randf_range(size_min, size_max),
            "color": color,
            "age": 0.0,
            "life": rng.randf_range(life_min, life_max),
            "drag": rng.randf_range(0.90, 0.96)
        })

func _find_active_boss() -> Dictionary:
    for e in enemies:
        if String(e["kind"]) == "boss" and float(e["hp"]) > 0.0:
            return e
    return {}

func _apply_initial_meta_bonuses() -> void:
    energy = GameData.START_ENERGY + meta.lv_energy * 20
    max_core_hp = GameData.MAX_CORE_HP + meta.lv_core_hp * 4
    core_hp = max_core_hp
    global_dmg_mult = 1.0 + float(meta.lv_damage) * 0.05
    emp_cooldown = maxf(8.0, GameData.EMP_BASE_COOLDOWN - float(meta.lv_emp_cd) * 1.2)

func _toggle_mute() -> void:
    meta.muted = not meta.muted
    audio_pool.set_muted(meta.muted)
    meta.save_data()
    if not meta.muted:
        audio_pool.play(GameData.SFX["place"], -10.0)
    _set_notice("사운드(BGM·효과음) 음소거됨 (V 키로 해제)" if meta.muted else "사운드(BGM·효과음) 활성화됨", 2.0)

func _build_slots() -> void:
    slots.clear()
    for i in range(GameData.INNER_RING_COUNT):
        var angle := TAU * float(i) / float(GameData.INNER_RING_COUNT) - PI * 0.5
        slots.append(GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.INNER_RING_RADIUS)
    for i in range(GameData.MID_RING_COUNT):
        var angle := TAU * (float(i) + 0.5) / float(GameData.MID_RING_COUNT) - PI * 0.5
        slots.append(GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.MID_RING_RADIUS)
    for i in range(GameData.OUTER_RING_COUNT):
        var angle := TAU * float(i) / float(GameData.OUTER_RING_COUNT) - PI * 0.5
        slots.append(GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.OUTER_RING_RADIUS)

    slot_neighbors.clear()
    for i in range(slots.size()):
        var nb: Array[int] = []
        for j in range(slots.size()):
            if i != j and slots[i].distance_to(slots[j]) <= GameData.SYNERGY_LINK_DIST:
                nb.append(j)
        slot_neighbors.append(nb)

func _beacon_aura_values(t: Dictionary) -> Dictionary:
    var def: Dictionary = GameData.TOWERS["beacon"]
    var level := int(t["level"])
    var oc := int(t.get("overclock", 0))
    var dmg_b := float(def["aura_dmg"]) + float(level - 1) * 0.05
    var rate_b := float(def["aura_rate"]) + float(level - 1) * 0.03
    var crit_b := 0.0
    if bool(t.get("evolved", false)):
        var evo: Dictionary = GameData.EVOLUTIONS["beacon"]
        dmg_b *= float(evo["aura_mult"])
        rate_b *= float(evo["aura_mult"])
        crit_b = float(evo["aura_crit"])
    dmg_b += float(oc) * 0.04
    rate_b += float(oc) * 0.025
    crit_b += float(oc) * 0.01
    return {"dmg": dmg_b, "rate": rate_b, "crit": crit_b}

func _recalculate_synergies() -> void:
    synergy_links.clear()
    for slot_idx in towers.keys():
        var t: Dictionary = towers[slot_idx]
        t["syn_dmg"] = 0.0
        t["syn_rate"] = 0.0
        t["syn_range"] = 0.0
        t["syn_crit"] = 0.0
        t["aura_dmg"] = 0.0
        t["aura_rate"] = 0.0
        t["aura_crit"] = 0.0
        t["buffed_targets"] = 0
        t["syn_names"] = []
        towers[slot_idx] = t

    for slot_idx in towers.keys():
        var t: Dictionary = towers[slot_idx]
        var my_type := String(t["type"])
        var applied_keys: Dictionary = {}
        var neighbors: Array = slot_neighbors[slot_idx]
        for nb_idx in neighbors:
            if not towers.has(nb_idx):
                continue
            var other_type := String(towers[nb_idx]["type"])
            var skey := GameData.synergy_key(my_type, other_type)
            if skey == "" or not GameData.SYNERGIES.has(skey):
                continue
            var sdef: Dictionary = GameData.SYNERGIES[skey]
            if slot_idx < nb_idx:
                synergy_links.append({
                    "a": slot_idx,
                    "b": nb_idx,
                    "key": skey,
                    "name": String(sdef["name"]),
                    "color": sdef["color"]
                })
            if not applied_keys.has(skey):
                applied_keys[skey] = true
                t["syn_dmg"] = float(t["syn_dmg"]) + float(sdef["dmg"])
                t["syn_rate"] = float(t["syn_rate"]) + float(sdef["rate"])
                t["syn_range"] = float(t["syn_range"]) + float(sdef["range"])
                t["syn_crit"] = float(t["syn_crit"]) + float(sdef["crit"])
                var names: Array = t["syn_names"]
                names.append(String(sdef["name"]))
                t["syn_names"] = names
        towers[slot_idx] = t

    for b_idx in towers.keys():
        var beacon: Dictionary = towers[b_idx]
        if String(beacon["type"]) != "beacon":
            continue
        var aura_r := _effective_range(beacon)
        var vals := _beacon_aura_values(beacon)
        var buffed := 0
        for other_idx in towers.keys():
            if other_idx == b_idx:
                continue
            var ally: Dictionary = towers[other_idx]
            if String(ally["type"]) == "beacon":
                continue
            if slots[b_idx].distance_to(slots[other_idx]) <= aura_r:
                ally["aura_dmg"] = minf(1.20, float(ally["aura_dmg"]) + float(vals["dmg"]))
                ally["aura_rate"] = minf(0.75, float(ally["aura_rate"]) + float(vals["rate"]))
                ally["aura_crit"] = minf(0.25, float(ally["aura_crit"]) + float(vals["crit"]))
                towers[other_idx] = ally
                buffed += 1
        beacon["buffed_targets"] = buffed
        towers[b_idx] = beacon

func _is_synergy_active(skey: String) -> bool:
    for link in synergy_links:
        if String(link.get("key", "")) == skey:
            return true
    return false

func _wave_speed_mult(target_wave: int) -> float:
    var mult := (1.0 + minf(0.55, float(maxi(0, target_wave - 1)) * 0.035)) * float(_diff_def()["speed_mult"])
    var anom_id := active_anomaly_id if (wave_active and target_wave == wave) else (upcoming_anomaly_id if target_wave == next_anomaly_wave else "")
    if anom_id == "solar_wind":
        mult *= 1.18
    elif anom_id == "gravity_rift":
        mult *= 0.82
    return mult

func _build_wave_plan(target_wave: int) -> Dictionary:
    var d := _diff_def()
    var base_count := 10 + target_wave * 4 + int(float(target_wave * target_wave) * 0.25)
    var count := int(round(float(base_count) * float(d["count_mult"])))
    var pattern_roll := target_wave % 3
    var p_name := "360° 궤도 포위"
    var p_color := Color("d58aff")
    if pattern_roll == 1:
        p_name = "전방위 성운 유입"
        p_color = Color("64e3ff")
    elif pattern_roll == 2:
        p_name = "국소 워프 돌파"
        p_color = Color("ffaa66")

    var counts := {"phantom": 0, "blinker": 0, "monolith": 0, "artillery": 0, "boss": 0}
    var kinds: Array[String] = []
    for i in range(count):
        var kind := "phantom"
        if target_wave >= 7 and i % 4 == 1:
            kind = "blinker"
        elif target_wave >= 3 and i % 5 == 2:
            kind = "blinker"

        if target_wave >= 8 and i % 4 == 3:
            kind = "monolith"
        elif target_wave >= 4 and i % 6 == 4:
            kind = "monolith"

        if target_wave >= 10 and i % 7 == 5:
            kind = "artillery"
        elif target_wave >= 6 and i % 9 == 5:
            kind = "artillery"

        kinds.append(kind)
        counts[kind] = int(counts[kind]) + 1

    var has_boss := (target_wave % 5 == 0)
    if has_boss:
        counts["boss"] = 1

    return {
        "wave": target_wave,
        "pattern_roll": pattern_roll,
        "pattern_name": p_name,
        "pattern_color": p_color,
        "kinds": kinds,
        "counts": counts,
        "total": count + (1 if has_boss else 0),
        "has_boss": has_boss,
        "speed_mult": _wave_speed_mult(target_wave)
    }

func _set_notice(text: String, duration: float = 3.0) -> void:
    notice_text = text
    notice_timer = duration

func _tower_display_name(t: Dictionary) -> String:
    var kind := String(t["type"])
    if bool(t.get("evolved", false)):
        return String(GameData.EVOLUTIONS[kind]["name"])
    return String(GameData.TOWERS[kind]["name"])

func _tower_color(t: Dictionary) -> Color:
    var kind := String(t["type"])
    if bool(t.get("evolved", false)):
        return GameData.EVOLUTIONS[kind]["color"]
    return GameData.TOWERS[kind]["color"]

func _can_merge(slot_a: int, slot_b: int) -> bool:
    if slot_a < 0 or slot_b < 0 or slot_a == slot_b:
        return false
    if not towers.has(slot_a) or not towers.has(slot_b):
        return false
    var a: Dictionary = towers[slot_a]
    var b: Dictionary = towers[slot_b]
    if bool(a.get("evolved", false)) or bool(b.get("evolved", false)):
        return false
    return String(a["type"]) == String(b["type"]) and int(a["level"]) == int(b["level"])

func _effective_damage(t: Dictionary) -> float:
    var od_mult := 1.15 if overdrive_active else 1.0
    return float(t["damage"]) * global_dmg_mult * (1.0 + float(t.get("syn_dmg", 0.0)) + float(t.get("aura_dmg", 0.0))) * od_mult

func _effective_range(t: Dictionary) -> float:
    var anom_mult := 0.88 if active_anomaly_id == "gravity_rift" else 1.0
    return float(t["range"]) * global_range_mult * (1.0 + float(t.get("syn_range", 0.0))) * anom_mult

func _effective_cooldown(t: Dictionary) -> float:
    var od_rate := 1.22 if overdrive_active else 1.0
    var anom_rate := 1.22 if active_anomaly_id == "solar_wind" else 1.0
    return maxf(0.10, float(t["cooldown"]) / (global_rate_mult * (1.0 + float(t.get("syn_rate", 0.0)) + float(t.get("aura_rate", 0.0))) * od_rate * anom_rate))

func _effective_crit_chance(t: Dictionary) -> float:
    var anom_crit := 0.14 if active_anomaly_id == "ion_nebula" else 0.0
    return minf(0.90, GameData.CRIT_CHANCE + bonus_crit_chance + float(t.get("syn_crit", 0.0)) + float(t.get("aura_crit", 0.0)) + anom_crit)

func _apply_stun(idx: int, duration: float, ignore_immune: bool = false) -> void:
    var e: Dictionary = enemies[idx]
    if not ignore_immune and float(e.get("stun_immune", 0.0)) > 0.0:
        return
    e["stun_timer"] = maxf(float(e["stun_timer"]), duration)
    if not ignore_immune:
        e["stun_immune"] = GameData.TOWER_STUN_IMMUNITY
    enemies[idx] = e

func _damage_core(amount: int, hit_pos: Vector2, is_heavy: bool = false) -> void:
    core_hp = maxi(0, core_hp - amount)
    core_hit_flash = 1.0
    _add_shake(0.55 if is_heavy else 0.32)
    audio_pool.play(GameData.SFX["pop"], -8.0)
    rings.append({"pos": hit_pos, "age": 0.0, "life": 0.42, "max_r": 64.0, "color": Color("ff5c82")})
    var out_dir := GameData.ARENA_CENTER.direction_to(hit_pos)
    _spawn_particles(hit_pos, 22 if is_heavy else 14, Color("ff5c82"), 110.0, 320.0, 2.0, 4.4, 0.28, 0.58, out_dir, 1.9)
    if core_hp <= 0 and not game_over:
        game_over = true
        wave_active = false
        active_anomaly_id = ""
        meta_lab_open = false
        codex_open = false
        victory_screen_open = false
        enemy_shots.clear()
        gravity_wells.clear()
        _add_shake(0.95)
        _spawn_particles(GameData.ARENA_CENTER, 48, Color("ff5c82"), 140.0, 460.0, 2.5, 5.5, 0.45, 0.90)
        var d := _diff_def()
        var run_result := meta.record_run(wave, total_kills, float(d["reward_mult"]), difficulty)
        last_run_earned = int(run_result["earned"])
        last_run_new_best = bool(run_result["new_best"])
        audio_pool.play(GameData.SFX["boss"], -6.0)
        _set_notice("코어 붕괴! [%s] 보상 +%d D 확보. R: 재시작 · T: 타이틀(난이도 변경)" % [String(d["name"]), last_run_earned], 999.0)

func _trigger_emp_storm_pulse() -> void:
    var keys := towers.keys()
    if keys.is_empty():
        return
    keys.shuffle()
    var hit := 0
    for k in range(mini(2, keys.size())):
        var s_idx := int(keys[k])
        var t: Dictionary = towers[s_idx]
        t["disabled_left"] = maxf(float(t.get("disabled_left", 0.0)), 1.6)
        towers[s_idx] = t
        rings.append({"pos": slots[s_idx], "age": 0.0, "life": 0.40, "max_r": 58.0, "color": Color("ff79c6")})
        _spawn_particles(slots[s_idx], 10, Color("ff79c6"), 60.0, 170.0, 1.6, 3.2, 0.22, 0.45)
        hit += 1
    if hit > 0:
        audio_pool.play(GameData.SFX["emp"], -15.0)
        _set_notice("자기장 폭풍 낙뢰! 무작위 포탑 %d기 일시 교란 (1.6초)" % hit, 2.2)

func _process(delta: float) -> void:
    visual_clock += delta
    if notice_timer > 0.0:
        notice_timer = maxf(0.0, notice_timer - delta)
    if core_hit_flash > 0.0:
        core_hit_flash = maxf(0.0, core_hit_flash - delta * 3.0)
    if emp_flash > 0.0:
        emp_flash = maxf(0.0, emp_flash - delta * 2.2)

    if shake_trauma > 0.0:
        shake_trauma = maxf(0.0, shake_trauma - delta * 2.3)
        var mag := shake_trauma * shake_trauma * 22.0
        shake_offset = Vector2(rng.randf_range(-mag, mag), rng.randf_range(-mag, mag))
    else:
        shake_offset = Vector2.ZERO

    var active_boss := _find_active_boss()
    if not active_boss.is_empty():
        var ratio := clampf(float(active_boss["hp"]) / maxf(1.0, float(active_boss["max_hp"])), 0.0, 1.0)
        if ratio > boss_hp_trail:
            boss_hp_trail = ratio
        else:
            boss_hp_trail = move_toward(boss_hp_trail, ratio, delta * 0.45)

    audio_pool.set_combat_mode(wave_active and not title_screen_open and not game_over and not victory_screen_open and not paused and not codex_open)

    var blocked := title_screen_open or paused or game_over or victory_screen_open or card_select_open or meta_lab_open or codex_open
    var sim_delta := 0.0 if blocked else delta * float(game_speed)
    if not blocked and not wave_active:
        drone_orbit_angle = fposmod(drone_orbit_angle + delta * GameData.DRONE_BASE_SPEED * drone_speed_mult * 0.65, TAU)

    if sim_delta > 0.0:
        _update_effects(sim_delta)
        if wave_active:
            if emp_cooldown_left > 0.0:
                var emp_rate := 2.0 if active_anomaly_id == "emp_storm" else 1.0
                emp_cooldown_left = maxf(0.0, emp_cooldown_left - sim_delta * emp_rate)
            if active_anomaly_id == "emp_storm":
                anomaly_emp_timer -= sim_delta
                if anomaly_emp_timer <= 0.0:
                    anomaly_emp_timer = 7.5
                    _trigger_emp_storm_pulse()
            _update_spawning(sim_delta)
            _update_gravity_wells(sim_delta)
            _update_enemies(sim_delta)
            _update_enemy_shots(sim_delta)
            _update_drones(sim_delta)
            _update_towers(sim_delta)
            if spawn_queue.is_empty() and enemies.is_empty():
                _finish_wave()
    queue_redraw()

func _update_drones(delta: float) -> void:
    if drone_count <= 0:
        return
    _sync_drone_cooldowns()
    var od_rate := 1.22 if overdrive_active else 1.0
    var od_dmg := 1.15 if overdrive_active else 1.0
    var anom_rate := 1.22 if active_anomaly_id == "solar_wind" else 1.0
    var anom_range := 0.88 if active_anomaly_id == "gravity_rift" else 1.0
    var anom_crit := 0.14 if active_anomaly_id == "ion_nebula" else 0.0
    drone_orbit_angle = fposmod(drone_orbit_angle + delta * GameData.DRONE_BASE_SPEED * drone_speed_mult * od_rate * anom_rate, TAU)

    var d_range := GameData.DRONE_BASE_RANGE * global_range_mult * anom_range
    var d_range_sq := d_range * d_range
    var d_cd := maxf(0.12, GameData.DRONE_BASE_COOLDOWN / (drone_speed_mult * global_rate_mult * od_rate * anom_rate))
    var d_dmg := GameData.DRONE_BASE_DAMAGE * drone_dmg_mult * global_dmg_mult * od_dmg

    for i in range(drone_count):
        drone_cooldowns[i] = maxf(0.0, drone_cooldowns[i] - delta)
        if drone_cooldowns[i] > 0.0:
            continue
        var d_pos := _drone_position(i)

        var best_shot := -1
        var best_shot_core_sq := 1.0e20
        for s_idx in range(enemy_shots.size()):
            var s_pos: Vector2 = enemy_shots[s_idx]["pos"]
            if d_pos.distance_squared_to(s_pos) <= d_range_sq:
                var c_sq := s_pos.distance_squared_to(GameData.ARENA_CENTER)
                if c_sq < best_shot_core_sq:
                    best_shot_core_sq = c_sq
                    best_shot = s_idx
        if best_shot >= 0:
            var intercept_pos: Vector2 = enemy_shots[best_shot]["pos"]
            enemy_shots.remove_at(best_shot)
            total_intercepts += 1
            beams.append({"a": d_pos, "b": intercept_pos, "age": 0.0, "life": 0.14, "width": 3.0, "color": Color("66ffe3"), "evo": true})
            rings.append({"pos": intercept_pos, "age": 0.0, "life": 0.22, "max_r": 24.0, "color": Color("66ffe3")})
            _spawn_particles(intercept_pos, 7, Color("66ffe3"), 60.0, 170.0, 1.4, 2.8, 0.16, 0.34)
            audio_pool.play(GameData.SFX["sentry"], -18.0)
            drone_cooldowns[i] = d_cd * 0.55
            continue

        var target_idx := _find_closest_to_core(d_pos, d_range)
        if target_idx >= 0:
            var target_pos: Vector2 = enemies[target_idx]["pos"]
            var is_crit := rng.randf() < minf(0.85, GameData.CRIT_CHANCE + bonus_crit_chance + anom_crit)
            var final_dmg := d_dmg * ((GameData.CRIT_MULT + bonus_crit_mult) if is_crit else 1.0)
            beams.append({"a": d_pos, "b": target_pos, "age": 0.0, "life": 0.13, "width": 2.6, "color": Color("66ffe3"), "evo": false})
            _damage_enemy(target_idx, final_dmg, 0.0, is_crit, Color("66ffe3"), false, "drone")
            _clean_dead_enemies()
            audio_pool.play(GameData.SFX["sentry"], -19.0)
            drone_cooldowns[i] = d_cd

func _start_wave() -> void:
    if title_screen_open or wave_active or game_over or victory_screen_open or card_select_open or meta_lab_open or codex_open:
        return
    wave += 1
    wave_active = true
    paused = false
    spawn_queue.clear()
    enemy_shots.clear()
    gravity_wells.clear()
    spawn_timer = 0.2

    # 우주 이상현상 발동 판정
    if wave == next_anomaly_wave:
        active_anomaly_id = upcoming_anomaly_id
        anomaly_emp_timer = 5.5
        next_anomaly_wave = wave + rng.randi_range(3, 4)
        _pick_upcoming_anomaly()
        _recalculate_synergies()
    else:
        active_anomaly_id = ""

    var log_idx := mini(wave - 1, GameData.WAVE_LOGS.size() - 1)
    if active_anomaly_id != "":
        var a: Dictionary = GameData.ANOMALIES[active_anomaly_id]
        current_field_log = "[우주 이상현상 // %s] %s (%s)" % [String(a["tag"]), String(a["name"]), String(a["desc"])]
    elif endless_mode:
        current_field_log = "[무한 궤도 작전 // %s // WAVE %d] 실드 함대와 궤도 포격함이 총공세를 펼치고 있습니다!" % [String(_diff_def()["name"]), wave]
    else:
        current_field_log = GameData.WAVE_LOGS[log_idx]

    var plan := _build_wave_plan(wave)
    var pattern_roll := int(plan["pattern_roll"])
    wave_pattern_name = String(plan["pattern_name"])
    var kinds: Array = plan["kinds"]
    var count := kinds.size()
    var swarm_angle := rng.randf_range(0.0, TAU)
    var base_delay := maxf(0.07, (0.66 - float(wave) * 0.036) / float(_diff_def()["count_mult"]))

    for i in range(count):
        var kind := String(kinds[i])
        var angle := rng.randf_range(0.0, TAU)
        var delay := base_delay
        if pattern_roll == 2:
            angle = swarm_angle + rng.randf_range(-0.36, 0.36)
            delay *= 0.78
        elif pattern_roll == 0:
            angle = TAU * float(i) / float(count)
            delay = 0.045 if (i % 8 != 7) else maxf(0.45, 0.95 - float(wave) * 0.03)

        spawn_queue.append({"kind": kind, "angle": angle, "delay": delay})

    if bool(plan["has_boss"]):
        spawn_queue.append({"kind": "boss", "angle": rng.randf_range(0.0, TAU), "delay": 1.0})
        audio_pool.play(GameData.SFX["boss"], -8.0)
        _add_shake(0.45)
        _set_notice("경고! Wave %d 보이드 레비아탄 접근 중! (실드 · EMP 교란 · 분열 주의)" % wave, 4.5)
    elif active_anomaly_id != "":
        var a: Dictionary = GameData.ANOMALIES[active_anomaly_id]
        audio_pool.play(GameData.SFX["merge"], -10.0)
        _add_shake(0.25)
        _set_notice("우주 이상현상 발생: [%s] — %s" % [String(a["name"]), String(a["desc"])], 4.5)
    else:
        audio_pool.play(GameData.SFX["place"], -12.0)
        var od_tag := " [오버드라이브 활성]" if overdrive_active else ""
        _set_notice("Wave %d 가동 — %s (%d기)%s" % [wave, wave_pattern_name, int(plan["total"]), od_tag], 3.0)

func _finish_wave() -> void:
    wave_active = false
    overdrive_active = false
    var had_anom := active_anomaly_id != ""
    active_anomaly_id = ""
    if had_anom:
        _recalculate_synergies()
    enemy_shots.clear()
    gravity_wells.clear()
    dragging_slot = -1
    drag_candidate_slot = -1
    meta.update_wave_record(wave, total_kills, difficulty)

    var bonus := 30 + wave * 8
    energy += bonus

    if wave == GameData.VICTORY_WAVE and not victory_achieved:
        victory_achieved = true
        victory_screen_open = true
        var d := _diff_def()
        last_victory_bonus = int(round(float(GameData.VICTORY_META_BONUS) * float(d["reward_mult"])))
        meta.meta_data += last_victory_bonus
        meta.save_data()
        audio_pool.play(GameData.SFX["merge"], -6.0)
        _spawn_particles(GameData.ARENA_CENTER, 42, Color("ffe074"), 110.0, 380.0, 2.2, 4.8, 0.45, 0.90)
        _spawn_particles(GameData.ARENA_CENTER, 30, Color("64e8ff"), 90.0, 320.0, 2.0, 4.4, 0.40, 0.85)
        _set_notice("[%s] WAVE %d 최종 방어 성공! 승리 보너스 +%d D 지급!" % [String(d["name"]), GameData.VICTORY_WAVE, last_victory_bonus], 6.0)
        return

    card_rerolls_used = 0
    _roll_research_cards()
    card_select_open = true
    audio_pool.play(GameData.SFX["place"], -10.0)
    _set_notice("Wave %d 방어 성공! (+%d E) 연구 프로토콜 3장 중 1장을 선택하세요. (R 키: 리롤)" % [wave, bonus], 5.0)

func _enter_endless_mode() -> void:
    victory_screen_open = false
    endless_mode = true
    card_rerolls_used = 0
    _roll_research_cards()
    card_select_open = true
    audio_pool.play(GameData.SFX["place"], -8.0)
    _set_notice("무한 모드 돌입! WAVE 20 연구 프로토콜을 선택한 뒤 WAVE 21을 준비하세요.", 5.0)

func _card_reroll_cost() -> int:
    return 60 + card_rerolls_used * 45

func _reroll_research_cards() -> void:
    if not card_select_open:
        return
    var cost := _card_reroll_cost()
    if energy < cost:
        _set_notice("카드 리롤 에너지가 부족합니다. (필요: %d E)" % cost, 2.2)
        return
    energy -= cost
    card_rerolls_used += 1
    _roll_research_cards()
    audio_pool.play(GameData.SFX["place"], -8.0)
    _set_notice("연구 프로토콜 재추첨 완료! (-%d E)" % cost, 2.2)

func _roll_research_cards() -> void:
    var pool: Array = []
    for c in GameData.RESEARCH_CARDS:
        if String(c["id"]) == "drone_add" and drone_count >= GameData.MAX_DRONE_COUNT:
            continue
        pool.append(c.duplicate(true))
    pool.shuffle()
    card_choices.clear()
    for i in range(mini(3, pool.size())):
        card_choices.append(pool[i])

func _apply_research_card(index: int) -> void:
    if not card_select_open or index < 0 or index >= card_choices.size():
        return
    var card: Dictionary = card_choices[index]
    var cid := String(card["id"])
    match cid:
        "dmg_all":
            global_dmg_mult += 0.13
        "rate_all":
            global_rate_mult += 0.10
        "range_all":
            global_range_mult += 0.10
            _recalculate_synergies()
        "crit_boost":
            bonus_crit_chance += 0.07
            bonus_crit_mult += 0.25
        "drone_add":
            drone_count = mini(GameData.MAX_DRONE_COUNT, drone_count + 1)
            _sync_drone_cooldowns()
            _spawn_particles(_drone_position(drone_count - 1), 16, Color("66ffe3"), 70.0, 190.0, 1.8, 3.6, 0.25, 0.50)
        "drone_boost":
            drone_dmg_mult += 0.35
            drone_speed_mult += 0.20
        "emp_power":
            emp_damage *= 1.35
            emp_radius = minf(600.0, emp_radius + 45.0)
        "emp_cd":
            emp_cooldown = maxf(8.0, emp_cooldown * 0.85)
            emp_cooldown_left = minf(emp_cooldown_left, emp_cooldown)
            emp_stun += 0.25
        "knockback":
            global_kb_mult = minf(GameData.MAX_KB_MULT, global_kb_mult + 0.15)
        "core_repair":
            max_core_hp += 2
            core_hp = mini(max_core_hp, core_hp + 6)
        "bounty":
            bonus_kill_energy += 1
        "energy_grant":
            energy += 85
    card_select_open = false
    card_choices.clear()
    audio_pool.play(GameData.SFX["place"], -8.0)
    _set_notice("연구 프로토콜 적용: [%s]" % String(card["title"]), 3.5)

func _buy_meta_upgrade(index: int) -> void:
    if index < 0 or index >= GameData.META_UPGRADES.size():
        return
    var info: Dictionary = GameData.META_UPGRADES[index]
    var key := String(info["key"])
    if meta.get_level(key) >= MetaStore.MAX_META_LEVEL:
        _set_notice("이미 최고 단계의 영구 연구입니다.", 2.0)
        return
    var cost := meta.get_cost(key)
    if not meta.buy_upgrade(key):
        _set_notice("영구 연구 데이터가 부족합니다. (필요: %d D)" % cost, 2.2)
        return

    if not game_over:
        match key:
            "energy":
                if wave == 0:
                    energy += 20
            "damage":
                global_dmg_mult += 0.05
            "core_hp":
                max_core_hp += 4
                core_hp += 4
            "emp_cd":
                emp_cooldown = maxf(8.0, emp_cooldown - 1.2)
                emp_cooldown_left = minf(emp_cooldown_left, emp_cooldown)

    audio_pool.play(GameData.SFX["merge"], -10.0)
    _set_notice("영구 연구 완료: %s Lv.%d" % [String(info["title"]), meta.get_level(key)], 2.8)

func _core_repair_cost() -> int:
    return 110 + core_repairs_used * 45

func _trigger_core_repair() -> void:
    if title_screen_open or game_over or victory_screen_open or card_select_open or meta_lab_open or codex_open:
        return
    if core_hp >= max_core_hp:
        _set_notice("코어 무결성이 이미 최대치입니다.", 2.0)
        return
    var cost := _core_repair_cost()
    if energy < cost:
        _set_notice("코어 수복 에너지가 부족합니다. (필요: %d E)" % cost, 2.2)
        return
    energy -= cost
    core_repairs_used += 1
    var healed := mini(4, max_core_hp - core_hp)
    core_hp += healed
    audio_pool.play(GameData.SFX["place"], -8.0)
    rings.append({"pos": GameData.ARENA_CENTER, "age": 0.0, "life": 0.45, "max_r": 120.0, "color": Color("5ef2c8")})
    _spawn_particles(GameData.ARENA_CENTER, 20, Color("5ef2c8"), 80.0, 220.0, 1.8, 3.6, 0.25, 0.52)
    _set_notice("코어 긴급 수복 완료! (+%d HP · -%d E)" % [healed, cost], 2.6)

func _overdrive_cost() -> int:
    return 130 + wave * 10 + overdrive_uses * 25

func _trigger_overdrive() -> void:
    if title_screen_open or game_over or victory_screen_open or card_select_open or meta_lab_open or codex_open:
        return
    if overdrive_active:
        _set_notice("전술 오버드라이브가 이미 가동 중입니다!", 2.0)
        return
    var cost := _overdrive_cost()
    if energy < cost:
        _set_notice("오버드라이브 에너지가 부족합니다. (필요: %d E)" % cost, 2.2)
        return
    energy -= cost
    overdrive_active = true
    overdrive_uses += 1
    _add_shake(0.28)
    audio_pool.play(GameData.SFX["merge"], -8.0)
    rings.append({"pos": GameData.ARENA_CENTER, "age": 0.0, "life": 0.55, "max_r": 240.0, "color": Color("ffe074")})
    _spawn_particles(GameData.ARENA_CENTER, 28, Color("ffe074"), 110.0, 320.0, 2.0, 4.2, 0.30, 0.62)
    _set_notice("전술 오버드라이브 가동! 이번 웨이브 전체 화력 +15% · 연사 +22% (-%d E)" % cost, 3.5)

func _trigger_emp() -> void:
    if title_screen_open or not wave_active or paused or game_over or victory_screen_open or card_select_open or meta_lab_open or codex_open:
        return
    if emp_cooldown_left > 0.0:
        _set_notice("EMP 충전 중입니다. (남은 시간: %.1f초)" % emp_cooldown_left, 1.8)
        return
    emp_cooldown_left = emp_cooldown
    emp_flash = 1.0
    _add_shake(0.62)
    audio_pool.play(GameData.SFX["emp"], -6.0)
    rings.append({"pos": GameData.ARENA_CENTER, "age": 0.0, "life": 0.48, "max_r": emp_radius, "color": Color("64e8ff")})
    rings.append({"pos": GameData.ARENA_CENTER, "age": 0.0, "life": 0.62, "max_r": emp_radius * 0.92, "color": Color("c29bff")})
    _spawn_particles(GameData.ARENA_CENTER, 32, Color("64e8ff"), 180.0, 480.0, 2.2, 4.6, 0.35, 0.68)
    _spawn_particles(GameData.ARENA_CENTER, 18, Color("c29bff"), 120.0, 360.0, 2.0, 4.0, 0.40, 0.72)

    for s_idx in range(enemy_shots.size() - 1, -1, -1):
        if Vector2(enemy_shots[s_idx]["pos"]).distance_to(GameData.ARENA_CENTER) <= emp_radius:
            _spawn_particles(enemy_shots[s_idx]["pos"], 6, Color("ff8066"), 60.0, 150.0, 1.5, 3.0, 0.18, 0.35)
            enemy_shots.remove_at(s_idx)

    var hit_count := 0
    var scaled_dmg := emp_damage * global_dmg_mult * (1.0 + float(wave) * 0.14)
    for i in range(enemies.size()):
        if float(enemies[i]["hp"]) <= 0.0:
            continue
        if enemies[i]["pos"].distance_to(GameData.ARENA_CENTER) <= emp_radius:
            var is_boss := String(enemies[i]["kind"]) == "boss"
            var stun_dur := emp_stun * (0.40 if is_boss else 1.0)
            _apply_stun(i, stun_dur, true)
            _damage_enemy(i, scaled_dmg, emp_knockback * global_kb_mult, false, Color("64e8ff"), true, "emp")
            hit_count += 1
    _clean_dead_enemies()
    _set_notice("코어 EMP 충격파 발동! 적 함선 %d기 마비 및 포격탄 요격" % hit_count, 2.8)

func _boss_emp_jam(center: Vector2) -> void:
    var jammed_count := 0
    for slot_idx in towers.keys():
        if slots[slot_idx].distance_to(center) <= GameData.BOSS_JAM_RADIUS:
            var t: Dictionary = towers[slot_idx]
            t["disabled_left"] = maxf(float(t.get("disabled_left", 0.0)), GameData.BOSS_JAM_DURATION)
            towers[slot_idx] = t
            jammed_count += 1
    _add_shake(0.36)
    rings.append({"pos": center, "age": 0.0, "life": 0.55, "max_r": GameData.BOSS_JAM_RADIUS, "color": Color("c56cf0")})
    rings.append({"pos": center, "age": 0.0, "life": 0.42, "max_r": GameData.BOSS_JAM_RADIUS * 0.65, "color": Color("ff79c6")})
    _spawn_particles(center, 22, Color("d58aff"), 120.0, 320.0, 2.0, 4.2, 0.30, 0.60)
    audio_pool.play(GameData.SFX["emp"], -11.0)
    if jammed_count > 0:
        _set_notice("보스 EMP 교란! 주변 포탑 %d기가 %.1f초간 마비됐습니다." % [jammed_count, GameData.BOSS_JAM_DURATION], 2.6)

func _boss_summon_split(center: Vector2) -> void:
    _add_shake(0.42)
    rings.append({"pos": center, "age": 0.0, "life": 0.50, "max_r": 120.0, "color": Color("54f2b8")})
    _spawn_particles(center, 24, Color("54f2b8"), 90.0, 280.0, 2.0, 4.0, 0.32, 0.62)
    audio_pool.play(GameData.SFX["boss"], -10.0)
    var base_angle := GameData.ARENA_CENTER.angle_to_point(center)
    var split_kinds := ["blinker", "blinker", "blinker", "phantom"]
    for k in range(split_kinds.size()):
        var offset_angle := base_angle + (float(k) - 1.5) * 0.45
        var spawn_pos := center + Vector2.from_angle(offset_angle) * 48.0
        _spawn_enemy_at(split_kinds[k], spawn_pos, 0.78)
    _set_notice("경고! 보스 체력 저하 — 위상 편대 4기 분열 소환!", 3.2)

func _pull_enemy_toward(idx: int, center: Vector2, force: float) -> void:
    var e: Dictionary = enemies[idx]
    var pos: Vector2 = e["pos"]
    var dist := pos.distance_to(center)
    if dist < 4.0:
        return
    var scale := 0.25 if String(e["kind"]) == "boss" else (0.50 if (String(e["kind"]) == "monolith" or float(e.get("shield_hp", 0.0)) > 0.0) else 1.0)
    var pull := minf(dist - 4.0, force * scale)
    e["pos"] = pos + pos.direction_to(center) * pull
    enemies[idx] = e

func _update_gravity_wells(delta: float) -> void:
    for i in range(gravity_wells.size() - 1, -1, -1):
        var w: Dictionary = gravity_wells[i]
        w["age"] = float(w["age"]) + delta
        w["tick_left"] = float(w["tick_left"]) - delta
        var w_pos: Vector2 = w["pos"]
        var w_r := float(w["radius"])
        var pull_speed := float(w["pull_per_sec"])

        for e_idx in range(enemies.size()):
            if float(enemies[e_idx]["hp"]) <= 0.0:
                continue
            if enemies[e_idx]["pos"].distance_to(w_pos) <= w_r:
                _pull_enemy_toward(e_idx, w_pos, pull_speed * delta)

        if float(w["tick_left"]) <= 0.0:
            w["tick_left"] = 0.30
            var dealt := 0.0
            for e_idx in range(enemies.size()):
                if float(enemies[e_idx]["hp"]) <= 0.0:
                    continue
                if enemies[e_idx]["pos"].distance_to(w_pos) <= w_r:
                    dealt += _damage_enemy(e_idx, float(w["tick_dmg"]), 0.0, false, w["color"], false, "gravity")
            var owner_slot := int(w["slot"])
            if dealt > 0.0 and towers.has(owner_slot) and String(towers[owner_slot]["type"]) == "gravity":
                towers[owner_slot]["total_damage"] = float(towers[owner_slot].get("total_damage", 0.0)) + dealt
            _clean_dead_enemies()

        if float(w["age"]) >= float(w["life"]):
            gravity_wells.remove_at(i)
        else:
            gravity_wells[i] = w

func _update_spawning(delta: float) -> void:
    if spawn_queue.is_empty():
        return
    spawn_timer -= delta
    while spawn_timer <= 0.0 and not spawn_queue.is_empty():
        var item: Dictionary = spawn_queue.pop_front()
        _spawn_enemy(String(item["kind"]), float(item["angle"]))
        spawn_timer += float(item["delay"])

func _spawn_enemy(kind: String, angle: float) -> void:
    var pos := GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.SPAWN_RADIUS
    _spawn_enemy_at(kind, pos, 1.0)

func _spawn_enemy_at(kind: String, pos: Vector2, hp_scale: float) -> void:
    var def: Dictionary = GameData.ENEMIES[kind]
    var d := _diff_def()
    var base_hp := (28.0 + float(wave) * 13.0 + float(wave * wave) * 1.65) * pow(1.05, float(maxi(0, wave - 4)))
    var hp := base_hp * float(def["hp_mult"]) * float(d["hp_mult"]) * hp_scale
    if active_anomaly_id == "dark_matter":
        hp *= 1.15
    var max_shield := hp * float(def.get("shield_ratio", 0.0))
    if active_anomaly_id == "ion_nebula":
        if max_shield > 0.0:
            max_shield *= 1.25
        else:
            max_shield = hp * 0.22
    var spd := float(def["speed"]) * _wave_speed_mult(wave)
    enemies.append({
        "kind": kind,
        "pos": pos,
        "hp": hp,
        "max_hp": hp,
        "shield_hp": max_shield,
        "max_shield": max_shield,
        "speed": spd,
        "radius": float(def["radius"]),
        "reward": int(def["reward"]),
        "core_dmg": int(def["core_dmg"]),
        "color": def["color"],
        "slow_timer": 0.0,
        "stun_timer": 0.0,
        "stun_immune": 0.0,
        "hit_flash": 0.0,
        "kb_resist": 0.0,
        "jam_timer": 3.5,
        "summoned_half": false,
        "stop_range": float(def.get("stop_range", 0.0)),
        "fire_interval": float(def.get("fire_interval", 0.0)),
        "fire_timer": float(def.get("fire_interval", 4.6)) * 0.7
    })
    if kind == "boss":
        boss_hp_trail = 1.0
        _add_shake(0.55)
        rings.append({"pos": pos, "age": 0.0, "life": 0.65, "max_r": 160.0, "color": Color("d58aff")})
        _spawn_particles(pos, 26, Color("d58aff"), 100.0, 310.0, 2.4, 4.8, 0.40, 0.75)

func _update_enemies(delta: float) -> void:
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        e["slow_timer"] = maxf(0.0, float(e["slow_timer"]) - delta)
        e["stun_timer"] = maxf(0.0, float(e["stun_timer"]) - delta)
        e["stun_immune"] = maxf(0.0, float(e.get("stun_immune", 0.0)) - delta)
        e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - delta * 6.0)
        e["kb_resist"] = maxf(0.0, float(e.get("kb_resist", 0.0)) - delta * 0.45)

        var pos: Vector2 = e["pos"]
        var kind := String(e["kind"])
        var is_boss := (kind == "boss")
        var has_shield := float(e.get("shield_hp", 0.0)) > 0.0
        var dist_to_core := pos.distance_to(GameData.ARENA_CENTER)

        if float(e["stun_timer"]) <= 0.0:
            var stop_range := float(e.get("stop_range", 0.0))
            if kind == "artillery" and dist_to_core <= stop_range:
                e["fire_timer"] = float(e["fire_timer"]) - delta
                if float(e["fire_timer"]) <= 0.0:
                    e["fire_timer"] = float(e["fire_interval"])
                    var shot_dir := pos.direction_to(GameData.ARENA_CENTER)
                    enemy_shots.append({
                        "pos": pos + shot_dir * 16.0,
                        "vel": shot_dir * 260.0,
                        "dmg": int(e["core_dmg"]),
                        "color": Color("ff7060")
                    })
                    rings.append({"pos": pos, "age": 0.0, "life": 0.28, "max_r": 36.0, "color": Color("ff7060")})
                    audio_pool.play(GameData.SFX["sentry"], -14.0)
            else:
                var slow_factor := 0.72 if has_shield else 0.50
                var move_speed := float(e["speed"]) * (slow_factor if float(e["slow_timer"]) > 0.0 else 1.0)
                var dir := pos.direction_to(GameData.ARENA_CENTER)
                pos += dir * move_speed * delta
                e["pos"] = pos
                dist_to_core = pos.distance_to(GameData.ARENA_CENTER)
                if is_boss:
                    e["jam_timer"] = float(e["jam_timer"]) - delta
                    if float(e["jam_timer"]) <= 0.0 and dist_to_core <= 460.0:
                        _boss_emp_jam(pos)
                        e["jam_timer"] = GameData.BOSS_JAM_INTERVAL

        if is_boss and not bool(e["summoned_half"]) and float(e["hp"]) <= float(e["max_hp"]) * 0.55 and float(e["hp"]) > 0.0:
            e["summoned_half"] = true
            enemies[i] = e
            _boss_summon_split(pos)
        else:
            enemies[i] = e

        if dist_to_core <= GameData.CORE_RADIUS + float(e["radius"]) * 0.55:
            var dmg_val := int(e["core_dmg"])
            enemies.remove_at(i)
            _damage_core(dmg_val, pos, is_boss)
            continue

func _update_enemy_shots(delta: float) -> void:
    for i in range(enemy_shots.size() - 1, -1, -1):
        var s: Dictionary = enemy_shots[i]
        var next_pos: Vector2 = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
        s["pos"] = next_pos
        if next_pos.distance_to(GameData.ARENA_CENTER) <= GameData.CORE_RADIUS:
            var dmg_val := int(s["dmg"])
            enemy_shots.remove_at(i)
            _damage_core(dmg_val, next_pos, false)
        else:
            enemy_shots[i] = s

func _update_towers(delta: float) -> void:
    for slot_idx in towers.keys():
        var t: Dictionary = towers[slot_idx]
        t["recoil"] = maxf(0.0, float(t["recoil"]) - delta * 8.0)
        t["disabled_left"] = maxf(0.0, float(t.get("disabled_left", 0.0)) - delta)
        if float(t["disabled_left"]) > 0.0:
            towers[slot_idx] = t
            continue
        if String(t["type"]) == "beacon":
            t["aim_angle"] = float(t["aim_angle"]) + delta * 0.75
            towers[slot_idx] = t
            continue
        t["cooldown_left"] = maxf(0.0, float(t["cooldown_left"]) - delta)
        if float(t["cooldown_left"]) <= 0.0:
            var origin := slots[slot_idx]
            var target_idx := _find_closest_to_core(origin, _effective_range(t))
            if target_idx >= 0:
                var target_pos: Vector2 = enemies[target_idx]["pos"]
                t["aim_angle"] = origin.angle_to_point(target_pos)
                t["recoil"] = 1.0
                _fire_tower(slot_idx, origin, t, target_idx)
                t["cooldown_left"] = _effective_cooldown(t)
        towers[slot_idx] = t

func _find_closest_to_core(origin: Vector2, attack_range: float) -> int:
    var best_idx := -1
    var best_core_dist_sq := 1.0e20
    var range_sq := attack_range * attack_range
    for i in range(enemies.size()):
        var e: Dictionary = enemies[i]
        if float(e["hp"]) <= 0.0:
            continue
        var e_pos: Vector2 = e["pos"]
        if origin.distance_squared_to(e_pos) <= range_sq:
            var core_dist_sq := e_pos.distance_squared_to(GameData.ARENA_CENTER)
            if core_dist_sq < best_core_dist_sq:
                best_core_dist_sq = core_dist_sq
                best_idx = i
    return best_idx

func _fire_tower(slot_idx: int, origin: Vector2, tower: Dictionary, primary_idx: int) -> void:
    var kind := String(tower["type"])
    var is_evo := bool(tower.get("evolved", false))
    var def: Dictionary = GameData.TOWERS[kind]
    var evo: Dictionary = GameData.EVOLUTIONS[kind]
    var color: Color = evo["color"] if is_evo else def["color"]
    var base_dmg := _effective_damage(tower)
    var crit_chance := _effective_crit_chance(tower)
    var crit_mult := GameData.CRIT_MULT + bonus_crit_mult
    var is_crit := rng.randf() < crit_chance
    var dmg := base_dmg * (crit_mult if is_crit else 1.0)
    var knockback := float(def["knockback"]) * global_kb_mult * (1.15 if is_evo else 1.0)
    var primary_pos: Vector2 = enemies[primary_idx]["pos"]
    var eff_range := _effective_range(tower)
    var dealt := 0.0

    audio_pool.play(GameData.SFX[kind], -12.5 if is_evo else -14.5)
    if is_evo:
        rings.append({"pos": origin, "age": 0.0, "life": 0.18, "max_r": 34.0, "color": color})

    if kind == "sentry":
        beams.append({"a": origin, "b": primary_pos, "age": 0.0, "life": 0.18 if is_evo else 0.14, "width": 7.5 if is_evo else 3.5, "color": color, "evo": is_evo})
        dealt += _damage_enemy(primary_idx, dmg, knockback, is_crit, color, false, kind)
        if is_evo:
            var splash := float(evo["splash"])
            rings.append({"pos": primary_pos, "age": 0.0, "life": 0.28, "max_r": splash, "color": color})
            rings.append({"pos": primary_pos, "age": 0.0, "life": 0.20, "max_r": splash * 0.55, "color": Color("ffffff")})
            for i in range(enemies.size()):
                if i == primary_idx or float(enemies[i]["hp"]) <= 0.0:
                    continue
                if enemies[i]["pos"].distance_to(primary_pos) <= splash:
                    dealt += _damage_enemy(i, dmg * 0.45, knockback * 0.45, false, color, false, kind)
    elif kind == "tesla":
        var max_targets := int(evo["targets"]) if is_evo else int(def["targets"])
        var range_sq := eff_range * eff_range
        var cands: Array[Dictionary] = []
        for i in range(enemies.size()):
            if float(enemies[i]["hp"]) <= 0.0:
                continue
            if origin.distance_squared_to(enemies[i]["pos"]) <= range_sq:
                cands.append({"idx": i, "d": enemies[i]["pos"].distance_squared_to(GameData.ARENA_CENTER)})
        cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
        for k in range(mini(max_targets, cands.size())):
            var idx := int(cands[k]["idx"])
            var target_p: Vector2 = enemies[idx]["pos"]
            beams.append({"a": origin, "b": target_p, "age": 0.0, "life": 0.20 if is_evo else 0.15, "width": 4.8 if is_evo else 3.0, "color": color, "zigzag": true, "evo": is_evo})
            if is_evo:
                rings.append({"pos": target_p, "age": 0.0, "life": 0.22, "max_r": 26.0, "color": color})
                var stun_scale := 0.35 if String(enemies[idx]["kind"]) == "boss" else 1.0
                _apply_stun(idx, float(evo["stun"]) * stun_scale, false)
            dealt += _damage_enemy(idx, dmg, knockback, is_crit, color, false, kind)
    elif kind == "prism":
        var dir := origin.direction_to(primary_pos)
        var beam_len := eff_range * 1.35
        var end_pos := origin + dir * beam_len
        beams.append({"a": origin, "b": end_pos, "age": 0.0, "life": 0.34 if is_evo else 0.24, "width": 15.0 if is_evo else 6.5, "color": color, "evo": is_evo})
        var hit_pad := 15.0 if is_evo else 10.0
        for i in range(enemies.size()):
            if float(enemies[i]["hp"]) <= 0.0:
                continue
            var offset: Vector2 = enemies[i]["pos"] - origin
            var along := offset.dot(dir)
            if along > 0.0 and along <= beam_len and absf(offset.cross(dir)) <= float(enemies[i]["radius"]) + hit_pad:
                var target_kind := String(enemies[i]["kind"])
                var final_dmg := dmg * (float(evo["heavy_mult"]) if (is_evo and target_kind in ["monolith", "boss"]) else 1.0)
                if is_evo:
                    rings.append({"pos": enemies[i]["pos"], "age": 0.0, "life": 0.22, "max_r": 28.0, "color": Color("fff6b0")})
                dealt += _damage_enemy(i, final_dmg, knockback, is_crit, color, false, kind)
    elif kind == "cryo":
        var splash := float(def["splash"]) * (float(evo["splash_mult"]) if is_evo else 1.0)
        var slow := float(evo["slow"]) if is_evo else float(def["slow"])
        beams.append({"a": origin, "b": primary_pos, "age": 0.0, "life": 0.24 if is_evo else 0.18, "width": 6.2 if is_evo else 3.2, "color": color, "evo": is_evo})
        rings.append({"pos": primary_pos, "age": 0.0, "life": 0.42 if is_evo else 0.34, "max_r": splash, "color": color})
        if is_evo:
            rings.append({"pos": primary_pos, "age": 0.0, "life": 0.30, "max_r": splash * 0.65, "color": Color("9cf0ff")})
        for i in range(enemies.size()):
            if float(enemies[i]["hp"]) <= 0.0:
                continue
            if enemies[i]["pos"].distance_to(primary_pos) <= splash:
                enemies[i]["slow_timer"] = maxf(float(enemies[i]["slow_timer"]), slow)
                if is_evo:
                    var freeze_scale := 0.35 if String(enemies[i]["kind"]) == "boss" else 1.0
                    _apply_stun(i, float(evo["freeze"]) * freeze_scale, false)
                dealt += _damage_enemy(i, dmg, 0.0, is_crit, color, false, kind)
    elif kind == "gravity":
        var pull_r := float(def["pull_radius"]) * (float(evo["pull_mult"]) if is_evo else 1.0)
        var pull_force := float(def["pull_force"]) * (float(evo["pull_mult"]) if is_evo else 1.0)
        beams.append({"a": origin, "b": primary_pos, "age": 0.0, "life": 0.26 if is_evo else 0.20, "width": 7.0 if is_evo else 4.0, "color": color, "evo": is_evo})
        rings.append({"pos": primary_pos, "age": 0.0, "life": 0.38, "max_r": pull_r, "color": color})
        for i in range(enemies.size()):
            if float(enemies[i]["hp"]) <= 0.0:
                continue
            if enemies[i]["pos"].distance_to(primary_pos) <= pull_r:
                _pull_enemy_toward(i, primary_pos, pull_force)
                dealt += _damage_enemy(i, dmg, 0.0, is_crit, color, false, kind)
        if is_evo:
            if gravity_wells.size() >= 6:
                gravity_wells.pop_front()
            gravity_wells.append({
                "pos": primary_pos,
                "radius": pull_r,
                "pull_per_sec": 78.0,
                "tick_dmg": dmg * 0.28,
                "tick_left": 0.30,
                "age": 0.0,
                "life": float(evo["well_duration"]),
                "color": color,
                "slot": slot_idx
            })

    tower["total_damage"] = float(tower.get("total_damage", 0.0)) + dealt
    _clean_dead_enemies()

func _damage_enemy(idx: int, amount: float, knockback: float, is_crit: bool, color: Color, is_emp: bool = false, source_type: String = "") -> float:
    var e: Dictionary = enemies[idx]
    var shield := float(e.get("shield_hp", 0.0))
    var remaining := amount
    var shield_dmg := 0.0
    var shield_broken := false

    if shield > 0.0:
        var shield_mult := 1.5 if source_type == "tesla" else 1.0
        var effective_to_shield := remaining * shield_mult
        shield_dmg = minf(shield, effective_to_shield)
        e["shield_hp"] = maxf(0.0, shield - shield_dmg)
        remaining = maxf(0.0, remaining - (shield_dmg / shield_mult))
        if float(e["shield_hp"]) <= 0.0:
            shield_broken = true

    var prev_hp := float(e["hp"])
    var hull_dmg := minf(prev_hp, remaining)
    e["hp"] = maxf(0.0, prev_hp - hull_dmg)
    e["hit_flash"] = 1.0

    var actual := shield_dmg + hull_dmg
    total_damage_dealt += actual

    var push_dir := GameData.ARENA_CENTER.direction_to(e["pos"])
    if knockback > 0.0:
        var kb_scale := 0.18 if String(e["kind"]) == "boss" else (0.38 if String(e["kind"]) == "monolith" else 1.0)
        if float(e.get("shield_hp", 0.0)) > 0.0:
            kb_scale *= 0.45
        var resist := float(e.get("kb_resist", 0.0))
        var dr := 1.0 / (1.0 + resist * 2.6)
        var cap := 84.0 if is_emp else 18.0
        var push := minf(cap, knockback * kb_scale * dr)
        var next_pos := Vector2(e["pos"]) + push_dir * push
        var max_r := GameData.SPAWN_RADIUS * 0.94
        if next_pos.distance_to(GameData.ARENA_CENTER) > max_r:
            next_pos = GameData.ARENA_CENTER + push_dir * max_r
        e["pos"] = next_pos
        e["kb_resist"] = minf(3.5, resist + (0.70 if is_emp else 0.55))
    enemies[idx] = e

    if shield_broken:
        rings.append({"pos": e["pos"], "age": 0.0, "life": 0.34, "max_r": float(e["radius"]) * 2.6, "color": Color("64f0ff")})
        _spawn_particles(e["pos"], 14, Color("64f0ff"), 80.0, 230.0, 1.8, 3.6, 0.22, 0.48)

    var hit_col := Color("78f0ff") if (shield_dmg > 0.0 and hull_dmg <= 0.0) else (Color("ffe678") if is_crit else color)
    _spawn_particles(e["pos"], 7 if is_crit else 3, hit_col, 70.0, 220.0 if is_crit else 155.0, 1.4, 3.2 if is_crit else 2.4, 0.16, 0.34, push_dir, 1.45)

    damage_texts.append({
        "pos": Vector2(e["pos"]) + Vector2(rng.randf_range(-8.0, 8.0), -12.0),
        "text": ("%d!" % int(round(actual))) if is_crit else str(int(round(actual))),
        "crit": is_crit,
        "color": hit_col,
        "age": 0.0,
        "life": 0.68
    })
    return actual

func _clean_dead_enemies() -> void:
    for i in range(enemies.size() - 1, -1, -1):
        if float(enemies[i]["hp"]) <= 0.0:
            var e: Dictionary = enemies[i]
            var is_boss := String(e["kind"]) == "boss"
            var reward := int(e["reward"]) + bonus_kill_energy
            if active_anomaly_id == "dark_matter":
                reward = int(round(float(reward) * 1.65))
            energy += reward
            total_kills += 1
            if is_boss:
                var boss_d := int(round(3.0 * float(_diff_def()["reward_mult"])))
                meta.meta_data += boss_d
                meta.save_data()
                _add_shake(0.70)
                _spawn_particles(e["pos"], 38, Color("d58aff"), 120.0, 390.0, 2.4, 5.2, 0.38, 0.80)
                _spawn_particles(e["pos"], 18, Color("ffe678"), 90.0, 260.0, 2.0, 4.0, 0.30, 0.65)
                rings.append({"pos": e["pos"], "age": 0.0, "life": 0.55, "max_r": 145.0, "color": Color("ffe678")})
                _set_notice("보이드 레비아탄 격파! 영구 연구 데이터 +%d D 획득" % boss_d, 3.5)
            else:
                _spawn_particles(e["pos"], 11, e["color"], 65.0, 210.0, 1.6, 3.4, 0.22, 0.48)
            audio_pool.play(GameData.SFX["pop"], -13.0 if is_boss else -16.0)
            rings.append({"pos": e["pos"], "age": 0.0, "life": 0.34, "max_r": float(e["radius"]) * 2.2, "color": e["color"]})
            enemies.remove_at(i)

func _update_effects(delta: float) -> void:
    for i in range(beams.size() - 1, -1, -1):
        beams[i]["age"] = float(beams[i]["age"]) + delta
        if float(beams[i]["age"]) >= float(beams[i]["life"]):
            beams.remove_at(i)
    for i in range(rings.size() - 1, -1, -1):
        rings[i]["age"] = float(rings[i]["age"]) + delta
        if float(rings[i]["age"]) >= float(rings[i]["life"]):
            rings.remove_at(i)
    for i in range(particles.size() - 1, -1, -1):
        var pt: Dictionary = particles[i]
        pt["pos"] = Vector2(pt["pos"]) + Vector2(pt["vel"]) * delta
        pt["vel"] = Vector2(pt["vel"]) * pow(float(pt["drag"]), delta * 60.0)
        pt["age"] = float(pt["age"]) + delta
        if float(pt["age"]) >= float(pt["life"]):
            particles.remove_at(i)
        else:
            particles[i] = pt
    for i in range(damage_texts.size() - 1, -1, -1):
        damage_texts[i]["age"] = float(damage_texts[i]["age"]) + delta
        if float(damage_texts[i]["age"]) >= float(damage_texts[i]["life"]):
            damage_texts.remove_at(i)

func _place_tower(slot_idx: int) -> void:
    if towers.has(slot_idx):
        return
    var def: Dictionary = GameData.TOWERS[selected_build_type]
    var cost := int(def["cost"])
    if energy < cost:
        _set_notice("에너지가 부족합니다. (필요: %d E)" % cost, 2.5)
        return
    energy -= cost
    towers[slot_idx] = {
        "type": selected_build_type,
        "level": 1,
        "overclock": 0,
        "evolved": false,
        "damage": float(def["damage"]),
        "cooldown": float(def["cooldown"]),
        "range": float(def["range"]),
        "cooldown_left": 0.1,
        "disabled_left": 0.0,
        "invested": cost,
        "total_damage": 0.0,
        "aim_angle": GameData.ARENA_CENTER.angle_to_point(slots[slot_idx]),
        "recoil": 0.0
    }
    selected_slot = slot_idx
    _recalculate_synergies()
    _spawn_particles(slots[slot_idx], 10, def["color"], 55.0, 150.0, 1.5, 3.0, 0.22, 0.42)
    var syn_names: Array = towers[slot_idx]["syn_names"]
    if not syn_names.is_empty():
        _set_notice("시너지 링크 활성화: [%s]" % ", ".join(syn_names), 2.6)
    audio_pool.play(GameData.SFX["place"], -10.0)

func _upgrade_cost(level: int) -> int:
    return GameData.UPGRADE_COST_BASE * level

func _overclock_cost(oc: int) -> int:
    return 180 + oc * 85 + oc * oc * 15

func _upgrade_tower(slot_idx: int) -> void:
    if not towers.has(slot_idx):
        return
    var t: Dictionary = towers[slot_idx]
    var level := int(t["level"])
    var is_evo := bool(t.get("evolved", false))

    if level >= GameData.MAX_TOWER_LEVEL:
        if not is_evo:
            _set_notice("최대 출력 레벨입니다. (같은 Lv.5 포탑 2기 합체 시 각성·무한 오버클럭 가능)", 3.0)
            return
        var oc := int(t.get("overclock", 0))
        var oc_cost := _overclock_cost(oc)
        if energy < oc_cost:
            _set_notice("오버클럭 에너지가 부족합니다. (필요: %d E)" % oc_cost, 2.4)
            return
        energy -= oc_cost
        t["overclock"] = oc + 1
        t["invested"] = int(t["invested"]) + oc_cost
        if String(t["type"]) == "beacon":
            t["range"] = minf(280.0, float(t["range"]) + 6.0)
        else:
            t["damage"] = float(t["damage"]) * 1.12
            t["cooldown"] = float(t["cooldown"]) * 0.97
            t["range"] = float(t["range"]) + 4.0
        towers[slot_idx] = t
        if String(t["type"]) == "beacon":
            _recalculate_synergies()
        rings.append({"pos": slots[slot_idx], "age": 0.0, "life": 0.36, "max_r": 70.0, "color": Color("ffe074")})
        _spawn_particles(slots[slot_idx], 16, Color("ffe074"), 70.0, 210.0, 1.8, 3.6, 0.24, 0.50)
        audio_pool.play(GameData.SFX["merge"], -11.0)
        _set_notice("%s 무한 오버클럭 +%d 완료! (-%d E)" % [_tower_display_name(t), oc + 1, oc_cost], 2.4)
        return

    var cost := _upgrade_cost(level)
    if energy < cost:
        _set_notice("강화 에너지가 부족합니다. (필요: %d E)" % cost, 2.5)
        return
    energy -= cost
    t["level"] = level + 1
    t["invested"] = int(t["invested"]) + cost
    t["damage"] = float(t["damage"]) * 1.30
    t["range"] = float(t["range"]) + 13.0
    t["cooldown"] = float(t["cooldown"]) * 0.95
    towers[slot_idx] = t
    if String(t["type"]) == "beacon":
        _recalculate_synergies()
    _spawn_particles(slots[slot_idx], 12, Color("ffe678"), 60.0, 170.0, 1.6, 3.2, 0.24, 0.48)
    audio_pool.play(GameData.SFX["place"], -8.0)
    _set_notice("%s Lv.%d 출력 강화 완료!" % [_tower_display_name(t), level + 1], 2.0)

func _sell_tower(slot_idx: int) -> void:
    if not towers.has(slot_idx):
        return
    var refund := int(round(float(towers[slot_idx]["invested"]) * GameData.REFUND_RATE))
    towers.erase(slot_idx)
    energy += refund
    if selected_slot == slot_idx:
        selected_slot = -1
    _recalculate_synergies()
    audio_pool.play(GameData.SFX["place"], -14.0)
    _set_notice("포탑 해체 완료 (+%d E 회수)" % refund, 2.0)

func _merge_towers(source_slot: int, target_slot: int) -> void:
    var src: Dictionary = towers[source_slot]
    var dst: Dictionary = towers[target_slot]
    var kind := String(dst["type"])
    var evo: Dictionary = GameData.EVOLUTIONS[kind]

    dst["level"] = mini(GameData.MAX_TOWER_LEVEL, int(dst["level"]) + 1)
    dst["overclock"] = 0
    dst["evolved"] = true
    dst["invested"] = int(dst["invested"]) + int(src["invested"])
    dst["total_damage"] = float(dst.get("total_damage", 0.0)) + float(src.get("total_damage", 0.0))
    dst["damage"] = float(dst["damage"]) * float(evo["dmg_mult"])
    dst["cooldown"] = float(dst["cooldown"]) * float(evo["cd_mult"])
    dst["range"] = float(dst["range"]) + float(evo["range_bonus"])
    dst["cooldown_left"] = 0.15
    dst["disabled_left"] = 0.0

    towers[target_slot] = dst
    towers.erase(source_slot)
    selected_slot = target_slot
    _recalculate_synergies()

    _add_shake(0.30)
    audio_pool.play(GameData.SFX["merge"], -8.0)
    rings.append({"pos": slots[target_slot], "age": 0.0, "life": 0.50, "max_r": 105.0, "color": evo["color"]})
    rings.append({"pos": slots[target_slot], "age": 0.0, "life": 0.36, "max_r": 66.0, "color": Color("ffffff")})
    _spawn_particles(slots[target_slot], 24, evo["color"], 90.0, 260.0, 2.0, 4.2, 0.30, 0.62)
    _set_notice("각성 진화 완료! [%s Lv.%d] — %s" % [String(evo["name"]), int(dst["level"]), String(evo["desc"])], 4.0)

func _finish_drag(target_slot: int) -> void:
    if not towers.has(dragging_slot):
        return
    if target_slot < 0 or target_slot == dragging_slot:
        selected_slot = dragging_slot
        return
    if _can_merge(dragging_slot, target_slot):
        _merge_towers(dragging_slot, target_slot)
        return

    var moved: Dictionary = towers[dragging_slot]
    if wave_active:
        moved["cooldown_left"] = maxf(float(moved["cooldown_left"]), 0.5)
    if towers.has(target_slot):
        var other: Dictionary = towers[target_slot]
        if wave_active:
            other["cooldown_left"] = maxf(float(other["cooldown_left"]), 0.5)
        towers[target_slot] = moved
        towers[dragging_slot] = other
        _set_notice("두 포탑의 위치를 맞바꿨습니다.", 2.0)
    else:
        towers.erase(dragging_slot)
        towers[target_slot] = moved
        _set_notice("포탑을 새 도킹 노드로 재배치했습니다.", 2.0)
    selected_slot = target_slot
    _recalculate_synergies()
    audio_pool.play(GameData.SFX["place"], -12.0)

func _point_to_slot(point: Vector2) -> int:
    for i in range(slots.size()):
        if point.distance_to(slots[i]) <= GameData.SLOT_RADIUS + 7.0:
            return i
    return -1

func _open_codex() -> void:
    codex_open = true
    meta_lab_open = false
    dragging_slot = -1
    drag_candidate_slot = -1

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
        _toggle_mute()
        return

    if codex_open:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_ESCAPE or event.keycode == KEY_G:
                codex_open = false
                return
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            if _codex_close_rect().has_point(event.position) or (not title_screen_open and _codex_button_rect().has_point(event.position)):
                codex_open = false
                return
        return

    if title_screen_open:
        if meta_lab_open:
            if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode == KEY_M):
                meta_lab_open = false
                return
            if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
                if _meta_close_rect().has_point(event.position):
                    meta_lab_open = false
                    return
                for i in range(GameData.META_UPGRADES.size()):
                    if _meta_card_rect(i).has_point(event.position):
                        _buy_meta_upgrade(i)
                        return
            return
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
                title_screen_open = false
                audio_pool.play(GameData.SFX["place"], -10.0)
            elif event.keycode == KEY_1:
                _select_difficulty("normal")
            elif event.keycode == KEY_2:
                _select_difficulty("hard")
            elif event.keycode == KEY_3:
                _select_difficulty("overdrive")
            elif event.keycode == KEY_M:
                meta_lab_open = true
            elif event.keycode == KEY_G:
                _open_codex()
            return
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            var p: Vector2 = event.position
            for i in range(GameData.DIFFICULTY_ORDER.size()):
                if _title_diff_rect(i).has_point(p):
                    _select_difficulty(String(GameData.DIFFICULTY_ORDER[i]))
                    return
            if _title_start_rect().has_point(p):
                title_screen_open = false
                audio_pool.play(GameData.SFX["place"], -10.0)
            elif _title_meta_rect().has_point(p):
                meta_lab_open = true
            elif _title_codex_rect().has_point(p):
                _open_codex()
            elif _title_mute_rect().has_point(p):
                _toggle_mute()
        return

    if victory_screen_open:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
                _enter_endless_mode()
                return
            elif event.keycode == KEY_R:
                skip_title_once = true
                get_tree().reload_current_scene()
                return
            elif event.keycode == KEY_T:
                skip_title_once = false
                get_tree().reload_current_scene()
                return
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            if _victory_endless_rect().has_point(event.position):
                _enter_endless_mode()
                return
            if _victory_restart_rect().has_point(event.position):
                skip_title_once = false
                get_tree().reload_current_scene()
                return
        return

    if game_over:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_R:
                skip_title_once = true
                get_tree().reload_current_scene()
                return
            elif event.keycode == KEY_T:
                skip_title_once = false
                get_tree().reload_current_scene()
                return
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            for i in range(GameData.META_UPGRADES.size()):
                if _meta_card_rect(i).has_point(event.position):
                    _buy_meta_upgrade(i)
                    return
        return

    if card_select_open:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_1:
                _apply_research_card(0)
            elif event.keycode == KEY_2:
                _apply_research_card(1)
            elif event.keycode == KEY_3:
                _apply_research_card(2)
            elif event.keycode == KEY_R:
                _reroll_research_cards()
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            if _card_reroll_rect().has_point(event.position):
                _reroll_research_cards()
                return
            for i in range(card_choices.size()):
                if _card_rect(i).has_point(event.position):
                    _apply_research_card(i)
                    return
        return

    if meta_lab_open:
        if event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_ESCAPE or event.keycode == KEY_M:
                meta_lab_open = false
                return
            elif event.keycode == KEY_G:
                _open_codex()
                return
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            if _meta_close_rect().has_point(event.position) or _meta_button_rect().has_point(event.position):
                meta_lab_open = false
                return
            if _codex_button_rect().has_point(event.position):
                _open_codex()
                return
            for i in range(GameData.META_UPGRADES.size()):
                if _meta_card_rect(i).has_point(event.position):
                    _buy_meta_upgrade(i)
                    return
        return

    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_SPACE:
            if wave_active:
                paused = not paused
            else:
                _start_wave()
        elif event.keycode == KEY_Q:
            _trigger_emp()
        elif event.keycode == KEY_E:
            _trigger_core_repair()
        elif event.keycode == KEY_F:
            _trigger_overdrive()
        elif event.keycode == KEY_U and selected_slot >= 0 and towers.has(selected_slot):
            _upgrade_tower(selected_slot)
        elif event.keycode == KEY_G:
            _open_codex()
        elif event.keycode == KEY_M and not wave_active:
            meta_lab_open = true
        elif event.keycode == KEY_1:
            selected_build_type = "sentry"
        elif event.keycode == KEY_2:
            selected_build_type = "tesla"
        elif event.keycode == KEY_3:
            selected_build_type = "prism"
        elif event.keycode == KEY_4:
            selected_build_type = "cryo"
        elif event.keycode == KEY_5:
            selected_build_type = "beacon"
        elif event.keycode == KEY_6:
            selected_build_type = "gravity"
        elif event.keycode == KEY_ESCAPE:
            dragging_slot = -1
            drag_candidate_slot = -1
            selected_slot = -1
        return

    if event is InputEventMouseMotion:
        if dragging_slot >= 0:
            drag_mouse_pos = event.position
        elif drag_candidate_slot >= 0 and towers.has(drag_candidate_slot):
            if event.position.distance_to(drag_start_pos) >= DRAG_THRESHOLD:
                dragging_slot = drag_candidate_slot
                drag_mouse_pos = event.position
                selected_slot = dragging_slot
        return

    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
        if dragging_slot >= 0 or drag_candidate_slot >= 0:
            dragging_slot = -1
            drag_candidate_slot = -1
            return
        var right_slot := _point_to_slot(event.position)
        if right_slot >= 0 and towers.has(right_slot):
            _sell_tower(right_slot)
        return

    if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if dragging_slot >= 0:
            _finish_drag(_point_to_slot(event.position))
            dragging_slot = -1
            drag_candidate_slot = -1
        elif drag_candidate_slot >= 0:
            selected_slot = drag_candidate_slot
            drag_candidate_slot = -1
        return

    if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
        return

    var pos: Vector2 = event.position
    if _mute_button_rect().has_point(pos):
        _toggle_mute()
        return
    if _codex_button_rect().has_point(pos):
        _open_codex()
        return
    if _meta_button_rect().has_point(pos):
        if not wave_active:
            meta_lab_open = true
        else:
            _set_notice("영구 연구소는 전투 준비 단계에서만 열 수 있습니다.", 2.0)
        return
    if _emp_button_rect().has_point(pos):
        _trigger_emp()
        return
    if _repair_button_rect().has_point(pos):
        _trigger_core_repair()
        return
    if _overdrive_button_rect().has_point(pos):
        _trigger_overdrive()
        return
    if _start_button_rect().has_point(pos):
        if not wave_active:
            _start_wave()
        else:
            paused = not paused
        return
    for s_idx in range(3):
        if _speed_button_rect(s_idx).has_point(pos):
            game_speed = s_idx + 1
            return
    for i in range(GameData.TOWER_ORDER.size()):
        var key := String(GameData.TOWER_ORDER[i])
        if _tower_button_rect(i).has_point(pos):
            selected_build_type = key
            selected_slot = -1
            return
    if selected_slot >= 0 and towers.has(selected_slot):
        if _upgrade_button_rect().has_point(pos):
            _upgrade_tower(selected_slot)
            return
        if _sell_button_rect().has_point(pos):
            _sell_tower(selected_slot)
            return

    if wave_active and pos.distance_to(GameData.ARENA_CENTER) <= GameData.CORE_RADIUS + 6.0:
        _trigger_emp()
        return

    var clicked_slot := _point_to_slot(pos)
    if clicked_slot >= 0:
        if towers.has(clicked_slot):
            drag_candidate_slot = clicked_slot
            drag_start_pos = pos
            drag_mouse_pos = pos
        else:
            _place_tower(clicked_slot)
    elif pos.x < GameData.ARENA_WIDTH:
        selected_slot = -1

func _reset_arena_transform() -> void:
    draw_set_transform(Vector2.ZERO if title_screen_open else shake_offset, 0.0, Vector2.ONE)

func _draw() -> void:
    _reset_arena_transform()
    _draw_arena()
    if title_screen_open:
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        _draw_title_screen()
        if meta_lab_open:
            _draw_meta_lab_overlay()
        if codex_open:
            _draw_codex_overlay()
        _draw_notice()
        return
    _draw_synergy_links()
    _draw_slots_and_towers()
    _draw_drones()
    _draw_gravity_wells()
    _draw_enemies()
    _draw_enemy_shots()
    _draw_effects()
    _draw_drag_preview()

    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    _draw_field_log_banner()
    var active_boss := _find_active_boss()
    if not active_boss.is_empty() and not game_over:
        _draw_boss_hp_bar(active_boss)
        if active_anomaly_id != "":
            _draw_active_anomaly_banner(146.0)
    elif wave_active and active_anomaly_id != "" and not game_over:
        _draw_active_anomaly_banner(74.0)
    elif not wave_active and not game_over and not victory_screen_open and not card_select_open and not meta_lab_open and not codex_open:
        _draw_next_wave_banner()
    _draw_panel()
    _draw_notice()
    if card_select_open:
        _draw_research_card_overlay()
    if meta_lab_open:
        _draw_meta_lab_overlay()
    if codex_open:
        _draw_codex_overlay()
    if victory_screen_open:
        _draw_victory_overlay()
    if game_over:
        _draw_game_over()

func _draw_arena() -> void:
    var w := GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH
    for y in range(-128, GameData.SCREEN_HEIGHT + 128, 128):
        for x in range(-128, w + 128, 128):
            draw_texture_rect(GameData.FLOOR_TEXTURE, Rect2(x, y, 128, 128), false)

    var center := Vector2(GameData.SCREEN_WIDTH * 0.5, GameData.SCREEN_HEIGHT * 0.5) if title_screen_open else GameData.ARENA_CENTER
    draw_circle(center + Vector2(-280, -220), 320.0, Color(0.24, 0.14, 0.58, 0.065))
    draw_circle(center + Vector2(260, 210), 340.0, Color(0.06, 0.34, 0.54, 0.060))
    draw_circle(center + Vector2(220, -260), 220.0, Color(0.38, 0.16, 0.50, 0.045))

    # 우주 이상현상 전장 색조 및 연출
    if not title_screen_open and wave_active and active_anomaly_id != "":
        var a_col: Color = GameData.ANOMALIES[active_anomaly_id]["color"]
        var pulse := 0.5 + 0.5 * sin(visual_clock * 2.5)
        draw_rect(Rect2(0, 0, float(w), float(GameData.SCREEN_HEIGHT)), Color(a_col.r, a_col.g, a_col.b, 0.045 + pulse * 0.025), true)
        if active_anomaly_id == "solar_wind":
            for s_i in range(14):
                var sx := fposmod(visual_clock * 420.0 + float(s_i) * 140.0, float(w) + 220.0) - 110.0
                var sy := fposmod(visual_clock * 140.0 + float(s_i) * 97.0, float(GameData.SCREEN_HEIGHT))
                draw_line(Vector2(sx, sy), Vector2(sx - 90.0, sy - 30.0), Color(1.0, 0.78, 0.32, 0.22), 1.8, true)

    for star in stars:
        var sp: Vector2 = star["pos"]
        if sp.x > float(w):
            continue
        var twinkle := 0.22 + 0.62 * absf(sin(visual_clock * float(star["speed"]) + float(star["phase"])))
        var sc: Color = star["color"]
        draw_circle(sp, float(star["size"]), Color(sc.r, sc.g, sc.b, twinkle))

    for mote in dust_motes:
        var mx := fposmod(float(mote["x"]) + visual_clock * float(mote["vx"]), float(w))
        var my := fposmod(float(mote["y"]) + visual_clock * float(mote["vy"]), float(GameData.SCREEN_HEIGHT))
        var ma := 0.14 + 0.18 * absf(sin(visual_clock * 1.1 + float(mote["phase"])))
        draw_circle(Vector2(mx, my), float(mote["size"]), Color(0.60, 0.85, 1.0, ma))

    var radar_angle := fposmod(visual_clock * 0.65, TAU)
    var radar_end := center + Vector2.from_angle(radar_angle) * 680.0
    draw_line(center, radar_end, Color(0.38, 0.88, 1.0, 0.18), 2.0, true)

    draw_arc(center, GameData.DRONE_ORBIT_RADIUS, 0.0, TAU, 56, Color(0.40, 1.0, 0.89, 0.18), 1.0, true)
    draw_arc(center, GameData.INNER_RING_RADIUS, 0.0, TAU, 72, Color(0.38, 0.78, 1.0, 0.26), 1.4, true)
    draw_arc(center, GameData.MID_RING_RADIUS, 0.0, TAU, 88, Color(0.48, 0.74, 1.0, 0.23), 1.4, true)
    draw_arc(center, GameData.OUTER_RING_RADIUS, 0.0, TAU, 108, Color(0.58, 0.64, 1.0, 0.20), 1.4, true)
    draw_arc(center, 520.0, 0.0, TAU, 108, Color(0.76, 0.48, 0.96, 0.11), 1.0, true)

    if not title_screen_open:
        var mpos := get_global_mouse_position()
        var emp_hover := (not meta_lab_open and not card_select_open and not codex_open and not victory_screen_open) and (_emp_button_rect().has_point(mpos) or mpos.distance_to(center) <= GameData.CORE_RADIUS + 8.0)
        var emp_ring_alpha := 0.48 if emp_hover else 0.12
        draw_arc(center, emp_radius, 0.0, TAU, 96, Color(0.40, 0.92, 1.0, emp_ring_alpha), 2.0 if emp_hover else 1.0, true)

        draw_string(display_font, center + Vector2(-30, -376), "000° N", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color(0.56, 0.78, 0.96, 0.55))
        draw_string(display_font, center + Vector2(382, 5), "090° E", HORIZONTAL_ALIGNMENT_LEFT, 68, 12, Color(0.56, 0.78, 0.96, 0.55))
        draw_string(display_font, center + Vector2(-30, 392), "180° S", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color(0.56, 0.78, 0.96, 0.55))
        draw_string(display_font, center + Vector2(-446, 5), "270° W", HORIZONTAL_ALIGNMENT_RIGHT, 62, 12, Color(0.56, 0.78, 0.96, 0.55))

    if emp_flash > 0.01:
        draw_circle(center, GameData.CORE_RADIUS + 46.0 * (1.0 - emp_flash), Color(0.40, 0.94, 1.0, emp_flash * 0.36))

    var core_tint := Color("ff6b8b") if core_hit_flash > 0.1 else (Color("c8ffff") if emp_flash > 0.2 else (Color("fff2b8") if overdrive_active else Color.WHITE))
    var offset := Vector2.ZERO if title_screen_open else shake_offset
    draw_set_transform(center + offset, visual_clock * (0.65 if overdrive_active else 0.32), Vector2.ONE)
    draw_texture_rect(GameData.CORE_TEXTURE, Rect2(-64, -64, 128, 128), false, core_tint)
    _reset_arena_transform()

    if not title_screen_open:
        var hp_ratio := clampf(float(core_hp) / float(max_core_hp), 0.0, 1.0)
        draw_arc(center, GameData.CORE_RADIUS + 11.0, -PI * 0.5, -PI * 0.5 + TAU * hp_ratio, 48, Color("64e8ff") if hp_ratio > 0.35 else Color("ff5c82"), 3.6, true)
        if overdrive_active:
            var od_pulse := 0.5 + 0.5 * sin(visual_clock * 7.0)
            draw_arc(center, GameData.CORE_RADIUS + 24.0 + od_pulse * 4.0, 0.0, TAU, 56, Color(1.0, 0.88, 0.42, 0.55 + od_pulse * 0.35), 2.4, true)
        if wave_active and emp_cooldown_left <= 0.0:
            var pulse := 0.5 + 0.5 * sin(visual_clock * 5.0)
            draw_arc(center, GameData.CORE_RADIUS + 18.0 + pulse * 4.0, 0.0, TAU, 48, Color(0.45, 0.95, 1.0, 0.45 + pulse * 0.35), 2.0, true)
        draw_string(display_font, center + Vector2(-40, 7), "%d/%d" % [core_hp, max_core_hp], HORIZONTAL_ALIGNMENT_CENTER, 80, 17, Color("040a14"))

func _draw_active_anomaly_banner(y_pos: float) -> void:
    var a: Dictionary = GameData.ANOMALIES[active_anomaly_id]
    var col: Color = a["color"]
    var pulse := 0.5 + 0.5 * sin(visual_clock * 4.8)
    var box := Rect2(24, y_pos, GameData.ARENA_WIDTH - 48, 38)
    draw_rect(box, Color(col.r * 0.16, col.g * 0.12, col.b * 0.18, 0.90), true)
    draw_rect(Rect2(box.position, Vector2(5, box.size.y)), col, true)
    draw_rect(box, Color(col.r, col.g, col.b, 0.48 + pulse * 0.35), false, 1.4)
    var extra := ("  ·  다음 낙뢰 %.1f초" % maxf(0.0, anomaly_emp_timer)) if active_anomaly_id == "emp_storm" else ""
    draw_string(display_font, box.position + Vector2(18, 25), "우주 이상현상 활성  //  %s" % String(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, 360, 15, col.lightened(0.25))
    draw_string(ui_font, box.position + Vector2(360, 25), "%s%s" % [String(a["desc"]), extra], HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 380, 15, Color("eef6ff"))

func _draw_drones() -> void:
    for i in range(drone_count):
        var angle := drone_orbit_angle + TAU * float(i) / float(maxi(1, drone_count))
        var pos := GameData.ARENA_CENTER + Vector2.from_angle(angle) * GameData.DRONE_ORBIT_RADIUS
        var tangent := Vector2.from_angle(angle + PI * 0.5)

        draw_line(pos, pos - tangent * 18.0, Color(0.40, 1.0, 0.89, 0.38), 3.0, true)
        draw_circle(pos, 11.0, Color(0.40, 1.0, 0.89, 0.14))

        var perp := Vector2.from_angle(angle)
        var poly := PackedVector2Array([
            pos + tangent * 11.0,
            pos - tangent * 7.0 + perp * 7.5,
            pos - tangent * 4.0,
            pos - tangent * 7.0 - perp * 7.5
        ])
        draw_colored_polygon(poly, Color("1a3c48"))
        draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color("ffe678") if overdrive_active else Color("66ffe3"), 1.8, true)
        draw_circle(pos, 3.0, Color("d8fff8"))

func _draw_gravity_wells() -> void:
    for w in gravity_wells:
        var pos: Vector2 = w["pos"]
        var r := float(w["radius"])
        var p := clampf(float(w["age"]) / float(w["life"]), 0.0, 1.0)
        var alpha := 1.0 - p * 0.7
        var col: Color = w["color"]
        draw_circle(pos, r * 0.85, Color(col.r, col.g, col.b, 0.08 * alpha))
        draw_circle(pos, 18.0, Color(0.04, 0.02, 0.10, 0.88 * alpha))
        draw_arc(pos, 20.0, visual_clock * 5.0, visual_clock * 5.0 + 4.8, 28, Color(col.r, col.g, col.b, 0.90 * alpha), 2.5, true)
        draw_arc(pos, r * 0.60, -visual_clock * 3.5, -visual_clock * 3.5 + 4.4, 36, Color(0.65, 0.85, 1.0, 0.45 * alpha), 1.6, true)
        draw_arc(pos, r, visual_clock * 1.8, visual_clock * 1.8 + 5.2, 48, Color(col.r, col.g, col.b, 0.32 * alpha), 1.4, true)

func _draw_boss_hp_bar(boss: Dictionary) -> void:
    var box := Rect2(24, 74, GameData.ARENA_WIDTH - 48, 66)
    var pulse := 0.5 + 0.5 * sin(visual_clock * 5.5)
    var hp := maxf(0.0, float(boss["hp"]))
    var max_hp := maxf(1.0, float(boss["max_hp"]))
    var ratio := clampf(hp / max_hp, 0.0, 1.0)
    var sh := maxf(0.0, float(boss.get("shield_hp", 0.0)))
    var max_sh := float(boss.get("max_shield", 0.0))

    draw_rect(box, Color(0.08, 0.03, 0.12, 0.92), true)
    draw_rect(Rect2(box.position, Vector2(5, box.size.y)), Color("d58aff"), true)
    draw_rect(box, Color(0.86, 0.42, 0.98, 0.55 + pulse * 0.35), false, 1.8)

    draw_texture_rect(GameData.ENEMY_TEXTURES["boss"], Rect2(box.position + Vector2(14, 9), Vector2(48, 48)), false)

    var text_x := box.position.x + 72.0
    var bar_w := box.size.x - 92.0
    draw_string(display_font, Vector2(text_x, box.position.y + 24), "CLASS-K BOSS // 보이드 레비아탄", HORIZONTAL_ALIGNMENT_LEFT, 360, 17, Color("f4d4ff"))

    var jam_left := maxf(0.0, float(boss.get("jam_timer", 0.0)))
    var jam_text := "EMP 교란 임박!" if jam_left < 1.2 else "EMP 교란 %.1f초" % jam_left
    var split_text := "분열 완료" if bool(boss.get("summoned_half", false)) else "분열 대기(55%)"
    draw_string(ui_font, Vector2(text_x + 340.0, box.position.y + 24), "%s  ·  %s" % [jam_text, split_text], HORIZONTAL_ALIGNMENT_CENTER, 320, 14, Color("ff94c2") if jam_left < 1.2 else Color("cbb8ff"))

    var hp_str := "실드 %d  |  HP %d/%d" % [int(ceil(sh)), int(ceil(hp)), int(round(max_hp))] if sh > 0.0 else "%d / %d  (%d%%)" % [int(ceil(hp)), int(round(max_hp)), int(round(ratio * 100.0))]
    draw_string(display_font, Vector2(text_x + bar_w - 280.0, box.position.y + 24), hp_str, HORIZONTAL_ALIGNMENT_RIGHT, 280, 15, Color("78f0ff") if sh > 0.0 else Color("ffe8a3"))

    var bar_rect := Rect2(text_x, box.position.y + 34, bar_w, 16.0)
    draw_rect(bar_rect, Color("1b1028"), true)
    draw_rect(Rect2(bar_rect.position, Vector2(bar_w * boss_hp_trail, bar_rect.size.y)), Color("ffe074"), true)
    draw_rect(Rect2(bar_rect.position, Vector2(bar_w * ratio, bar_rect.size.y)), Color("d6459a"), true)
    draw_rect(Rect2(bar_rect.position, Vector2(bar_w * ratio, 5.0)), Color("ff9ce0"), true)

    var split_x := bar_rect.position.x + bar_w * 0.55
    draw_line(Vector2(split_x, bar_rect.position.y), Vector2(split_x, bar_rect.position.y + bar_rect.size.y), Color(1.0, 1.0, 1.0, 0.75), 2.0)
    draw_rect(bar_rect, Color("b464e6"), false, 1.3)

    if max_sh > 0.0 and sh > 0.0:
        var sh_rect := Rect2(text_x, box.position.y + 52, bar_w, 6.0)
        draw_rect(sh_rect, Color("102436"), true)
        draw_rect(Rect2(sh_rect.position, Vector2(bar_w * clampf(sh / max_sh, 0.0, 1.0), sh_rect.size.y)), Color("64f0ff"), true)

func _draw_next_wave_banner() -> void:
    var plan := _build_wave_plan(wave + 1)
    var box := Rect2(24, 74, GameData.ARENA_WIDTH - 48, 54)
    var p_col: Color = plan["pattern_color"]
    var has_boss := bool(plan["has_boss"])

    draw_rect(box, Color(0.04, 0.07, 0.14, 0.88), true)
    draw_rect(Rect2(box.position, Vector2(4, box.size.y)), Color("ff5c82") if has_boss else p_col, true)
    draw_rect(box, Color("ff5c82") if has_boss else Color(0.28, 0.48, 0.72, 0.60), false, 1.4 if has_boss else 1.0)

    draw_string(display_font, box.position + Vector2(16, 34), "NEXT W.%d" % int(plan["wave"]), HORIZONTAL_ALIGNMENT_LEFT, 125, 17, Color("ffe074"))
    var tag_rect := Rect2(box.position + Vector2(138, 13), Vector2(158, 28))
    draw_rect(tag_rect, Color(p_col.r, p_col.g, p_col.b, 0.16), true)
    draw_rect(tag_rect, Color(p_col.r, p_col.g, p_col.b, 0.75), false, 1.1)
    draw_string(display_font, tag_rect.position + Vector2(0, 19), String(plan["pattern_name"]), HORIZONTAL_ALIGNMENT_CENTER, tag_rect.size.x, 13, p_col.lightened(0.2))

    var counts: Dictionary = plan["counts"]
    var cursor_x := box.position.x + 314.0
    for kind in ["phantom", "blinker", "monolith", "artillery"]:
        var cnt := int(counts[kind])
        if cnt <= 0:
            continue
        var edef: Dictionary = GameData.ENEMIES[kind]
        draw_texture_rect(GameData.ENEMY_TEXTURES[kind], Rect2(cursor_x, box.position.y + 11, 30, 30), false)
        draw_string(ui_font, Vector2(cursor_x + 34, box.position.y + 33), "%s ×%d" % [String(edef["name"]), cnt], HORIZONTAL_ALIGNMENT_LEFT, 128, 14, Color("dceeff"))
        cursor_x += 164.0

    var spd_bonus := int(round((float(plan["speed_mult"]) - 1.0) * 100.0))
    if has_boss:
        var pulse := 0.5 + 0.5 * sin(visual_clock * 5.0)
        var warn_rect := Rect2(box.position.x + box.size.x - 236.0, box.position.y + 11, 220.0, 32.0)
        draw_rect(warn_rect, Color(0.32, 0.08, 0.22, 0.75 + pulse * 0.2), true)
        draw_rect(warn_rect, Color("ff6b9d"), false, 1.6)
        draw_texture_rect(GameData.ENEMY_TEXTURES["boss"], Rect2(warn_rect.position + Vector2(8, 2), Vector2(28, 28)), false)
        draw_string(display_font, warn_rect.position + Vector2(40, 22), "BOSS 레비아탄 출현!", HORIZONTAL_ALIGNMENT_LEFT, 174, 14, Color("ffd6e7"))
    else:
        var meta_str := "총 %d기 · 이속 +%d%%" % [int(plan["total"]), spd_bonus] if spd_bonus > 0 else "총 %d기 예고" % int(plan["total"])
        draw_string(display_font, Vector2(box.position.x + box.size.x - 228.0, box.position.y + 33), meta_str, HORIZONTAL_ALIGNMENT_RIGHT, 212, 14, Color("9ec4e6"))

    # 다음 웨이브에 우주 이상현상이 예정되어 있으면 사전 예고 바 표시
    if wave + 1 == next_anomaly_wave and GameData.ANOMALIES.has(upcoming_anomaly_id):
        var a: Dictionary = GameData.ANOMALIES[upcoming_anomaly_id]
        var acol: Color = a["color"]
        var abox := Rect2(24, 134, GameData.ARENA_WIDTH - 48, 36)
        draw_rect(abox, Color(acol.r * 0.14, acol.g * 0.11, acol.b * 0.18, 0.90), true)
        draw_rect(Rect2(abox.position, Vector2(4, abox.size.y)), acol, true)
        draw_rect(abox, Color(acol.r, acol.g, acol.b, 0.72), false, 1.2)
        draw_string(display_font, abox.position + Vector2(18, 24), "이상현상 예고  //  %s" % String(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, 320, 14, acol.lightened(0.25))
        draw_string(ui_font, abox.position + Vector2(330, 24), String(a["desc"]), HORIZONTAL_ALIGNMENT_LEFT, abox.size.x - 350, 14, Color("eef6ff"))

func _draw_victory_overlay() -> void:
    var w := float(GameData.ARENA_WIDTH)
    var d := _diff_def()
    draw_rect(Rect2(Vector2.ZERO, Vector2(w, GameData.SCREEN_HEIGHT)), Color(0.015, 0.03, 0.07, 0.88), true)

    var box := Rect2((w - 860.0) * 0.5, 220.0, 860.0, 560.0)
    draw_rect(box, Color(0.05, 0.09, 0.17, 0.95), true)
    draw_rect(Rect2(box.position, Vector2(box.size.x, 6.0)), d["color"], true)
    draw_rect(box, Color("64e3ff"), false, 1.8)

    draw_string(display_font, Vector2(box.position.x, 280), "MISSION ACCOMPLISHED  //  %s MODE" % String(d["tag"]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, d["color"])
    draw_string(display_font, Vector2(box.position.x, 344), "최종 방어 승리!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 50, Color("ffe680"))
    draw_string(ui_font, Vector2(box.position.x, 388), "[%s] 난이도 WAVE %d 보이드 함대 총공세를 완전히 격퇴했습니다!" % [String(d["name"]), GameData.VICTORY_WAVE], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 19, Color("dceeff"))

    var stat_box := Rect2(box.position.x + 60.0, 422.0, box.size.x - 120.0, 168.0)
    draw_rect(stat_box, Color("0c1528"), true)
    draw_rect(stat_box, Color("2e4e73"), false, 1.2)

    var mvp := _get_mvp_tower()
    draw_string(ui_font, stat_box.position + Vector2(0, 42), "총 격파: %s기   |   누적 피해: %s   |   드론 요격: %d발" % [_format_int(total_kills), _format_int(int(round(total_damage_dealt))), total_intercepts], HORIZONTAL_ALIGNMENT_CENTER, stat_box.size.x, 18, Color("e8f6ff"))
    var mvp_line := "MVP 포탑: %s Lv.%d  (누적 딜량 %s)" % [String(mvp["name"]), int(mvp["level"]), _format_int(int(round(float(mvp["damage"]))))] if int(mvp["level"]) > 0 else "MVP 포탑: 없음"
    draw_string(display_font, stat_box.position + Vector2(0, 88), mvp_line, HORIZONTAL_ALIGNMENT_CENTER, stat_box.size.x, 18, Color("70f3ff"))
    draw_string(display_font, stat_box.position + Vector2(0, 134), "승리 보너스 영구 연구 데이터: +%d D (×%.1f)   |   보유: %d D" % [last_victory_bonus, float(d["reward_mult"]), meta.meta_data], HORIZONTAL_ALIGNMENT_CENTER, stat_box.size.x, 17, Color("ffe074"))

    _draw_btn(_victory_endless_rect(), "무한 모드 계속하기 (Wave 21+)", Color("1d7568"), 19, true)
    _draw_btn(_victory_restart_rect(), "타이틀로 (난이도 변경 / T)", Color("324f73"), 17, false)
    draw_string(ui_font, Vector2(box.position.x, 744), "R 키로 같은 난이도 즉시 재시작, T 키로 타이틀에서 상위 난이도에 도전할 수 있습니다.", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, Color("99bce0"))

func _draw_title_screen() -> void:
    draw_rect(Rect2(Vector2.ZERO, Vector2(GameData.SCREEN_WIDTH, GameData.SCREEN_HEIGHT)), Color(0.015, 0.025, 0.06, 0.68), true)
    var cx := GameData.SCREEN_WIDTH * 0.5
    var box := Rect2(cx - 460.0, 165.0, 920.0, 735.0)
    var cur_d := _diff_def()
    draw_rect(box, Color(0.035, 0.055, 0.11, 0.90), true)
    draw_rect(Rect2(box.position, Vector2(box.size.x, 4.0)), cur_d["color"], true)
    draw_rect(box, Color(0.32, 0.52, 0.78, 0.65), false, 1.5)

    draw_string(display_font, Vector2(box.position.x, 224), "DEEP SPACE ORBITAL COMMAND  //  SECTOR 09", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, Color("93c8ff"))
    draw_string(display_font, Vector2(box.position.x, 294), "ASTRAL AEGIS", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 56, Color("f2f9ff"))
    draw_string(ui_font, Vector2(box.position.x, 342), "360° 궤도 코어 방어 · 6종 포탑 & 위성 드론 · 우주 이상현상", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, Color("a9c7e6"))

    var rec_box := Rect2(cx - 360.0, 372.0, 720.0, 62.0)
    draw_rect(rec_box, Color(0.06, 0.10, 0.18, 0.92), true)
    draw_rect(rec_box, Color(0.28, 0.44, 0.66, 0.7), false, 1.2)
    draw_string(ui_font, rec_box.position + Vector2(0, 38), "최고 도달: WAVE %d   |   최고 격파: %d기   |   영구 연구 데이터: %d D" % [meta.best_wave, meta.best_kills, meta.meta_data], HORIZONTAL_ALIGNMENT_CENTER, rec_box.size.x, 17, Color("dff2ff"))

    draw_string(display_font, Vector2(box.position.x, 460), "작전 난이도 선택  (키 1–3)", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 14, Color("9ec4e6"))
    var mpos := get_global_mouse_position()
    for i in range(GameData.DIFFICULTY_ORDER.size()):
        var key := String(GameData.DIFFICULTY_ORDER[i])
        var d: Dictionary = GameData.DIFFICULTIES[key]
        var rect := _title_diff_rect(i)
        var selected := (difficulty == key)
        var hovered := rect.has_point(mpos)
        var col: Color = d["color"]
        var fill := col.darkened(0.54 if selected else (0.72 if hovered else 0.84))
        draw_rect(rect, fill, true)
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4.0)), col if selected else col.darkened(0.35), true)
        draw_rect(rect, col if (selected or hovered) else Color("2b4363"), false, 2.2 if selected else 1.2)
        draw_string(display_font, rect.position + Vector2(0, 26), "[%d] %s" % [i + 1, String(d["name"])], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 17, Color("ffffff") if selected else Color("cfe4f7"))
        var diff_best := meta.get_diff_best_wave(key)
        draw_string(ui_font, rect.position + Vector2(0, 46), "보상 ×%.1f  ·  최고 W.%d" % [float(d["reward_mult"]), diff_best], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, col.lightened(0.2) if selected else Color("9ab8d6"))

    draw_string(ui_font, Vector2(box.position.x, 558), String(cur_d["desc"]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, cur_d["color"].lightened(0.25))

    _draw_btn(_title_start_rect(), "작전 개시 — [%s]  (Space / Enter)" % String(cur_d["name"]), Color("1d6f7a"), 21, true)
    _draw_btn(_title_meta_rect(), "영구 연구소   [M]   (보유: %d D)" % meta.meta_data, Color("3c3068"), 18, false)
    _draw_btn(_title_codex_rect(), "시너지 도감   [G]", Color("1f4d68"), 16, false)
    var mute_label := "사운드: OFF   [V]" if meta.muted else "사운드: ON   [V]"
    _draw_btn(_title_mute_rect(), mute_label, Color("5a2e42") if meta.muted else Color("1d3c5c"), 16, false)

    draw_string(ui_font, Vector2(box.position.x, 858), "조작: 1–6 포탑 · U 강화/오버클럭 · Q EMP · E 수복 · F 오버드라이브 · G 도감", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, Color("8fb2d4"))

func _draw_synergy_links() -> void:
    var pulse := 0.5 + 0.5 * sin(visual_clock * 3.5)
    for link in synergy_links:
        var a_idx := int(link["a"])
        var b_idx := int(link["b"])
        var col: Color = link["color"]
        var is_focused := (selected_slot == a_idx or selected_slot == b_idx)
        var alpha := (0.76 + pulse * 0.24) if is_focused else (0.34 + pulse * 0.14)
        var width := 3.4 if is_focused else 1.9
        draw_line(slots[a_idx], slots[b_idx], Color(col.r, col.g, col.b, alpha), width, true)
        var mid := slots[a_idx].lerp(slots[b_idx], 0.5)
        draw_circle(mid, 3.6 if is_focused else 2.4, Color(col.r, col.g, col.b, minf(1.0, alpha + 0.18)))

func _draw_slots_and_towers() -> void:
    var mouse_pos := get_global_mouse_position()
    for i in range(slots.size()):
        var center := slots[i]
        var hovered := (not card_select_open and not meta_lab_open and not codex_open and not victory_screen_open and not game_over) and mouse_pos.distance_to(center) <= GameData.SLOT_RADIUS + 6.0
        var pad_tint := Color(1.0, 1.0, 1.0, 0.98) if hovered else Color(0.76, 0.88, 1.0, 0.72)
        draw_texture_rect(GameData.SLOT_TEXTURE, Rect2(center - Vector2(26, 26), Vector2(52, 52)), false, pad_tint)

        if not towers.has(i):
            if hovered and dragging_slot < 0:
                var anom_r := 0.88 if active_anomaly_id == "gravity_rift" else 1.0
                var preview_range := float(GameData.TOWERS[selected_build_type]["range"]) * global_range_mult * anom_r
                draw_arc(center, preview_range, 0.0, TAU, 64, Color(0.42, 0.90, 1.0, 0.24), 1.5, true)
                _draw_synergy_preview_for(i, selected_build_type, -1)
            continue

        var t: Dictionary = towers[i]
        var alpha := 0.25 if i == dragging_slot else 1.0
        _draw_tower_body(center, t, alpha, i == selected_slot)

        if dragging_slot >= 0 and _can_merge(dragging_slot, i):
            var pulse := 0.5 + 0.5 * sin(visual_clock * 7.0)
            draw_arc(center, GameData.SLOT_RADIUS + 6.0 + pulse * 3.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.35, 0.65 + pulse * 0.35), 2.5, true)

func _draw_synergy_preview_for(target_slot: int, tower_type: String, ignore_slot: int) -> void:
    var neighbors: Array = slot_neighbors[target_slot]
    for nb_idx in neighbors:
        if nb_idx == ignore_slot or not towers.has(nb_idx):
            continue
        var skey := GameData.synergy_key(tower_type, String(towers[nb_idx]["type"]))
        if skey != "" and GameData.SYNERGIES.has(skey):
            var col: Color = GameData.SYNERGIES[skey]["color"]
            draw_line(slots[target_slot], slots[nb_idx], Color(col.r, col.g, col.b, 0.88), 2.8, true)

func _draw_tower_body(center: Vector2, t: Dictionary, alpha: float, is_selected: bool) -> void:
    var kind := String(t["type"])
    var is_evo := bool(t.get("evolved", false))
    var oc := int(t.get("overclock", 0))
    var is_jammed := float(t.get("disabled_left", 0.0)) > 0.0
    var col := _tower_color(t)
    var level := int(t["level"])

    if kind == "beacon":
        var aura_r := _effective_range(t)
        var aura_alpha := (0.28 if is_selected else 0.10) * alpha
        draw_circle(center, aura_r, Color(col.r, col.g, col.b, aura_alpha * 0.28))
        draw_arc(center, aura_r, 0.0, TAU, 56, Color(col.r, col.g, col.b, aura_alpha + 0.08), 1.4, true)

    if is_selected:
        draw_arc(center, _effective_range(t), 0.0, TAU, 64, Color(col.r, col.g, col.b, 0.30), 1.6, true)
        draw_arc(center, GameData.SLOT_RADIUS + 8.0, 0.0, TAU, 32, Color("ffea8a"), 2.2, true)

    if is_evo:
        var pulse := 0.5 + 0.5 * sin(visual_clock * 4.2)
        draw_circle(center, GameData.SLOT_RADIUS + 7.0 + pulse * 2.5, Color(col.r, col.g, col.b, (0.14 + pulse * 0.08) * alpha))
        draw_arc(center, GameData.SLOT_RADIUS + 5.0, visual_clock * 1.6, visual_clock * 1.6 + 4.8, 36, Color(col.r, col.g, col.b, 0.92 * alpha), 2.6, true)
        draw_arc(center, GameData.SLOT_RADIUS - 1.0, -visual_clock * 2.1, -visual_clock * 2.1 + 3.9, 28, Color(1.0, 0.92, 0.55, 0.72 * alpha) if oc > 0 else Color(1.0, 1.0, 1.0, 0.58 * alpha), 1.6, true)
        for orb_i in range(3):
            var orb_ang := visual_clock * 2.4 + TAU * float(orb_i) / 3.0
            var orb_pos := center + Vector2.from_angle(orb_ang) * (GameData.SLOT_RADIUS + 5.0)
            draw_circle(orb_pos, 3.0, Color(col.r, col.g, col.b, 0.95 * alpha))
            draw_circle(orb_pos, 1.4, Color(1.0, 1.0, 1.0, 0.95 * alpha))

    var aim := float(t["aim_angle"])
    var recoil_offset := Vector2.from_angle(aim) * (-float(t["recoil"]) * 4.5)
    var tex: Texture2D = GameData.TOWER_TEXTURES[kind]
    var sprite_scale := 1.18 if is_evo else 0.96
    var sprite_tint := Color("a569bd") if is_jammed else (col.lightened(0.38) if is_evo else Color.WHITE)
    sprite_tint.a = alpha * (0.65 if is_jammed else 1.0)
    draw_set_transform(center + recoil_offset + shake_offset, aim, Vector2.ONE * sprite_scale)
    draw_texture_rect(tex, Rect2(-26, -26, 52, 52), false, sprite_tint)
    _reset_arena_transform()

    if is_jammed:
        draw_arc(center, GameData.SLOT_RADIUS + 3.0, visual_clock * 8.0, visual_clock * 8.0 + 3.8, 24, Color("e056fd"), 2.4, true)
        var jam_rect := Rect2(center + Vector2(-20, -40), Vector2(40, 17))
        draw_rect(jam_rect, Color(0.18, 0.04, 0.20, 0.92 * alpha), true)
        draw_rect(jam_rect, Color(1.0, 0.47, 0.78, alpha), false, 1.2)
        draw_string(display_font, jam_rect.position + Vector2(0, 13), "교란", HORIZONTAL_ALIGNMENT_CENTER, jam_rect.size.x, 11, Color(1.0, 0.78, 0.92, alpha))
    elif is_evo:
        var badge_w := 56.0 if oc > 0 else 42.0
        var badge_rect := Rect2(center + Vector2(-badge_w * 0.5, -42), Vector2(badge_w, 18))
        var border_col := Color(1.0, 0.88, 0.42, 0.98 * alpha) if oc > 0 else Color(col.r, col.g, col.b, 0.95 * alpha)
        var label_txt := ("각성+%d" % oc) if oc > 0 else "각성"
        draw_rect(badge_rect, Color(0.05, 0.09, 0.17, 0.92 * alpha), true)
        draw_rect(badge_rect, border_col, false, 1.4)
        draw_string(display_font, badge_rect.position + Vector2(0, 13.5), label_txt, HORIZONTAL_ALIGNMENT_CENTER, badge_rect.size.x, 11 if oc > 0 else 12, Color("ffe885") if oc > 0 else Color(col.r, col.g, col.b, alpha).lightened(0.25))
    draw_string(display_font, center + Vector2(-28, 37), "★".repeat(level), HORIZONTAL_ALIGNMENT_CENTER, 56, 11, Color(1.0, 0.92, 0.50, alpha))

func _draw_enemies() -> void:
    for e in enemies:
        var pos: Vector2 = e["pos"]
        var kind := String(e["kind"])
        var r := float(e["radius"])
        var tex: Texture2D = GameData.ENEMY_TEXTURES[kind]
        var angle := pos.angle_to_point(GameData.ARENA_CENTER)

        if kind == "artillery" and pos.distance_to(GameData.ARENA_CENTER) <= float(e.get("stop_range", 0.0)) + 2.0 and float(e["stun_timer"]) <= 0.0:
            var fi := maxf(0.1, float(e["fire_interval"]))
            var charge := clampf(1.0 - float(e["fire_timer"]) / fi, 0.0, 1.0)
            draw_line(pos, GameData.ARENA_CENTER, Color(1.0, 0.35, 0.30, 0.12 + charge * 0.42), 1.2 + charge * 1.4, true)
            if charge > 0.72:
                draw_circle(pos + Vector2.from_angle(angle) * 14.0, 3.0 + charge * 3.5, Color(1.0, 0.65, 0.45, charge))

        var tint := Color.WHITE
        if float(e["hit_flash"]) > 0.2:
            tint = Color(2.0, 2.0, 2.0, 1.0)
        elif float(e["stun_timer"]) > 0.0:
            tint = Color("b8f6ff")
        elif float(e["slow_timer"]) > 0.0:
            tint = Color("7ce2ff")
        var size := r * 2.5
        draw_set_transform(pos + shake_offset, angle, Vector2.ONE)
        draw_texture_rect(tex, Rect2(-size * 0.5, -size * 0.5, size, size), false, tint)
        _reset_arena_transform()

        var sh := float(e.get("shield_hp", 0.0))
        var max_sh := float(e.get("max_shield", 0.0))
        if sh > 0.0 and max_sh > 0.0:
            draw_circle(pos, r + 5.0, Color(0.32, 0.88, 1.0, 0.12))
            draw_arc(pos, r + 5.0, 0.0, TAU, 28, Color(0.42, 0.94, 1.0, 0.72), 2.0, true)

        if kind == "boss" and float(e["jam_timer"]) < 1.2:
            var warn_p := 1.0 - clampf(float(e["jam_timer"]) / 1.2, 0.0, 1.0)
            draw_arc(pos, r + 10.0 + warn_p * 18.0, 0.0, TAU, 32, Color(0.88, 0.34, 0.99, 0.35 + warn_p * 0.5), 2.2, true)
        if float(e["stun_timer"]) > 0.0:
            draw_arc(pos, r + 4.0, visual_clock * 6.0, visual_clock * 6.0 + 4.0, 20, Color("64e8ff"), 2.2, true)

        var bar_w := r * 2.2
        var bar_pos := pos + Vector2(-bar_w * 0.5, -r - 12.0)
        draw_rect(Rect2(bar_pos, Vector2(bar_w, 4.0)), Color("141b2c"), true)
        draw_rect(Rect2(bar_pos, Vector2(bar_w * clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0), 4.0)), Color("ff5c82"), true)
        if sh > 0.0 and max_sh > 0.0:
            var sh_pos := bar_pos + Vector2(0.0, 5.0)
            draw_rect(Rect2(sh_pos, Vector2(bar_w, 3.0)), Color("0f2236"), true)
            draw_rect(Rect2(sh_pos, Vector2(bar_w * clampf(sh / max_sh, 0.0, 1.0), 3.0)), Color("64f0ff"), true)

func _draw_enemy_shots() -> void:
    for s in enemy_shots:
        var pos: Vector2 = s["pos"]
        var vel: Vector2 = s["vel"]
        var c: Color = s["color"]
        draw_line(pos, pos - vel.normalized() * 18.0, Color(c.r, c.g, c.b, 0.55), 5.0, true)
        draw_circle(pos, 6.5, Color(c.r, c.g, c.b, 0.95))
        draw_circle(pos, 3.0, Color("fff3c4"))

func _draw_effects() -> void:
    for b in beams:
        var p := clampf(float(b["age"]) / float(b["life"]), 0.0, 1.0)
        var fade := 1.0 - p
        var c: Color = b["color"]
        var is_evo := bool(b.get("evo", false))
        var w := float(b["width"]) * (1.0 - p * 0.35)
        var col := Color(c.r, c.g, c.b, fade * 0.94)
        var glow_col := Color(c.r, c.g, c.b, fade * 0.34)
        var core_col := Color(1.0, 1.0, 1.0, fade * 0.96)
        var a: Vector2 = b["a"]
        var end_pt: Vector2 = b["b"]

        if bool(b.get("zigzag", false)):
            if is_evo:
                var m1 := a.lerp(end_pt, 0.33) + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0))
                var m2 := a.lerp(end_pt, 0.67) + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0))
                var pts := PackedVector2Array([a, m1, m2, end_pt])
                draw_polyline(pts, glow_col, w * 2.2, true)
                draw_polyline(pts, col, w, true)
                draw_polyline(pts, core_col, maxf(1.5, w * 0.42), true)
            else:
                var mid := a.lerp(end_pt, 0.5) + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0))
                draw_line(a, mid, col, w, true)
                draw_line(mid, end_pt, col, w, true)
        else:
            if is_evo:
                draw_line(a, end_pt, glow_col, w * 2.1, true)
                draw_line(a, end_pt, col, w, true)
                draw_line(a, end_pt, core_col, maxf(2.0, w * 0.38), true)
            else:
                draw_line(a, end_pt, col, w, true)

    for r in rings:
        var p := clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
        var c: Color = r["color"]
        draw_arc(r["pos"], float(r["max_r"]) * p, 0.0, TAU, 48, Color(c.r, c.g, c.b, 1.0 - p), 3.0, true)

    for pt in particles:
        var p := clampf(float(pt["age"]) / float(pt["life"]), 0.0, 1.0)
        var fade := 1.0 - p
        var c: Color = pt["color"]
        var pos: Vector2 = pt["pos"]
        var vel: Vector2 = pt["vel"]
        var sz := float(pt["size"]) * (1.0 - p * 0.45)
        draw_line(pos, pos - vel * 0.028, Color(c.r, c.g, c.b, fade * 0.65), maxf(1.2, sz * 0.8), true)
        draw_circle(pos, sz, Color(c.r, c.g, c.b, fade * 0.95))

    for dt in damage_texts:
        var p := clampf(float(dt["age"]) / float(dt["life"]), 0.0, 1.0)
        var c: Color = dt["color"]
        var pos: Vector2 = dt["pos"] + Vector2(0.0, -26.0 * p)
        var fsize := 18 if bool(dt["crit"]) else 14
        draw_string(display_font, pos + Vector2(-28, 0), String(dt["text"]), HORIZONTAL_ALIGNMENT_CENTER, 56, fsize, Color(c.r, c.g, c.b, 1.0 - p))

func _draw_drag_preview() -> void:
    if dragging_slot < 0 or not towers.has(dragging_slot):
        return
    var t: Dictionary = towers[dragging_slot]
    var target_slot := _point_to_slot(drag_mouse_pos)
    if target_slot >= 0:
        if _can_merge(dragging_slot, target_slot):
            var evo: Dictionary = GameData.EVOLUTIONS[String(t["type"])]
            var evo_col: Color = evo["color"]
            draw_arc(slots[target_slot], GameData.SLOT_RADIUS + 10.0, 0.0, TAU, 36, Color("ffe074"), 3.2, true)
            draw_arc(slots[target_slot], _effective_range(t) + float(evo["range_bonus"]) * global_range_mult, 0.0, TAU, 64, Color(evo_col.r, evo_col.g, evo_col.b, 0.35), 1.8, true)
            draw_string(display_font, slots[target_slot] + Vector2(-115, -44), "각성 진화 → %s" % String(evo["name"]), HORIZONTAL_ALIGNMENT_CENTER, 230, 15, Color("ffe885"))
        else:
            _draw_synergy_preview_for(target_slot, String(t["type"]), dragging_slot)
            draw_arc(slots[target_slot], GameData.SLOT_RADIUS + 6.0, 0.0, TAU, 32, Color("5ef2c8"), 2.5, true)
            draw_arc(slots[target_slot], _effective_range(t), 0.0, TAU, 64, Color(0.4, 0.95, 0.8, 0.28), 1.5, true)
            if towers.has(target_slot) and target_slot != dragging_slot:
                draw_string(display_font, slots[target_slot] + Vector2(-45, -38), "위치 교환", HORIZONTAL_ALIGNMENT_CENTER, 90, 14, Color("5ef2c8"))
    else:
        draw_arc(drag_mouse_pos, _effective_range(t), 0.0, TAU, 64, Color(1.0, 0.4, 0.45, 0.22), 1.2, true)
    _draw_tower_body(drag_mouse_pos, t, 0.85, false)

func _draw_field_log_banner() -> void:
    var box := Rect2(24, 18, GameData.ARENA_WIDTH - 48, 48)
    var bar_col := Color("64e3ff")
    if active_anomaly_id != "":
        bar_col = GameData.ANOMALIES[active_anomaly_id]["color"]
    elif overdrive_active:
        bar_col = Color("ffe074")
    draw_rect(box, Color(0.035, 0.06, 0.12, 0.84), true)
    draw_rect(Rect2(box.position, Vector2(4, box.size.y)), bar_col, true)
    draw_rect(box, Color(0.26, 0.46, 0.72, 0.55), false, 1.0)
    draw_string(ui_font, box.position + Vector2(18, 31), current_field_log, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 32, 16, Color("dceeff"))

func _draw_panel() -> void:
    var panel_rect := Rect2(GameData.ARENA_WIDTH, 0, GameData.SCREEN_WIDTH - GameData.ARENA_WIDTH, GameData.SCREEN_HEIGHT)
    draw_rect(panel_rect, Color("070c18"), true)
    draw_rect(Rect2(GameData.ARENA_WIDTH, 0, 3, GameData.SCREEN_HEIGHT), Color("3c6e9c"), true)

    var x := float(GameData.ARENA_WIDTH) + 32.0
    var d := _diff_def()
    var d_col: Color = d["color"]
    draw_string(display_font, Vector2(x, 34), "ORBITAL COMMAND // SEC-09", HORIZONTAL_ALIGNMENT_LEFT, 260, 13, Color("84b8e6"))
    draw_string(display_font, Vector2(x + 250, 34), "BEST W.%d" % meta.get_diff_best_wave(difficulty), HORIZONTAL_ALIGNMENT_RIGHT, 120, 14, d_col)
    _draw_btn(_mute_button_rect(), "SOUND OFF" if meta.muted else "SOUND ON", Color("5c2d40") if meta.muted else Color("1c4260"), 12, false)

    draw_string(display_font, Vector2(x, 66), "ASTRAL AEGIS", HORIZONTAL_ALIGNMENT_LEFT, 250, 26, Color("f0f8ff"))
    var diff_badge := Rect2(x + 318.0, 44.0, 178.0, 26.0)
    draw_rect(diff_badge, Color(d_col.r, d_col.g, d_col.b, 0.16), true)
    draw_rect(diff_badge, d_col, false, 1.3)
    draw_string(display_font, diff_badge.position + Vector2(0, 18), "%s  (보상 ×%.1f)" % [String(d["name"]), float(d["reward_mult"])], HORIZONTAL_ALIGNMENT_CENTER, diff_badge.size.x, 12, d_col.lightened(0.2))
    draw_line(Vector2(x, 78), Vector2(x + 496, 78), Color(0.24, 0.42, 0.64, 0.7), 1.2)

    draw_string(display_font, Vector2(x, 108), "에너지  %d E" % energy, HORIZONTAL_ALIGNMENT_LEFT, 250, 21, Color("64e3ff"))
    var wave_label := "ENDLESS W.%d" % wave if endless_mode else "WAVE %d / %d" % [wave, GameData.VICTORY_WAVE]
    draw_string(display_font, Vector2(x + 250, 108), wave_label, HORIZONTAL_ALIGNMENT_RIGHT, 246, 20, Color("d58aff") if endless_mode else Color("ffe074"))
    draw_string(ui_font, Vector2(x, 137), "코어 무결성  %d / %d" % [core_hp, max_core_hp], HORIZONTAL_ALIGNMENT_LEFT, 240, 15, Color("ff82a0"))
    draw_string(ui_font, Vector2(x + 236, 137), "격파 %d  ·  데이터 %d D" % [total_kills, meta.meta_data], HORIZONTAL_ALIGNMENT_RIGHT, 260, 15, Color("cbb8ff"))

    draw_rect(Rect2(x, 149, 496, 10), Color("162036"), true)
    draw_rect(Rect2(x, 149, 496.0 * float(core_hp) / float(max_core_hp), 10), Color("ff5c82"), true)

    draw_string(display_font, Vector2(x, 184), "궤도 포탑 배치 (%d/36 · 키 1–6)" % towers.size(), HORIZONTAL_ALIGNMENT_LEFT, 496, 15, Color("9ec0e0"))
    var mpos := get_global_mouse_position()
    for i in range(GameData.TOWER_ORDER.size()):
        var key := String(GameData.TOWER_ORDER[i])
        var def: Dictionary = GameData.TOWERS[key]
        var r := _tower_button_rect(i)
        var col: Color = def["color"]
        var selected := (selected_build_type == key)
        var hovered := r.has_point(mpos)
        var fill := col.darkened(0.56 if selected else (0.70 if hovered else 0.80))
        draw_rect(r, fill, true)
        draw_rect(r, col if (selected or hovered) else col.darkened(0.35), false, 2.0 if selected else 1.1)
        draw_texture_rect(GameData.TOWER_TEXTURES[key], Rect2(r.position + Vector2(8, 12), Vector2(36, 36)), false)
        draw_string(display_font, r.position + Vector2(50, 23), "[%d] %s" % [i + 1, def["name"]], HORIZONTAL_ALIGNMENT_LEFT, 138, 14, Color("ffffff"))
        draw_string(display_font, r.position + Vector2(180, 23), "%dE" % int(def["cost"]), HORIZONTAL_ALIGNMENT_RIGHT, 54, 14, Color("8eeeff"))
        draw_string(ui_font, r.position + Vector2(50, 46), String(def["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 186, 11, Color("cde2f5"))

    var info_rect := Rect2(x, 398, 496, 164)
    draw_rect(info_rect, Color("0d1526"), true)
    draw_rect(info_rect, Color("315075"), false, 1.4)
    if selected_slot >= 0 and towers.has(selected_slot):
        var t: Dictionary = towers[selected_slot]
        var kind := String(t["type"])
        var is_evo := bool(t.get("evolved", false))
        var level := int(t["level"])
        var oc := int(t.get("overclock", 0))
        var title_col := _tower_color(t)
        var tag_prefix := "[각성] " if is_evo else ""
        var lv_str := ("Lv.%d+%d" % [level, oc]) if oc > 0 else ("Lv.%d" % level)

        draw_texture_rect(GameData.TOWER_TEXTURES[kind], Rect2(info_rect.position + Vector2(14, 14), Vector2(46, 46)), false, title_col.lightened(0.3) if is_evo else Color.WHITE)
        draw_string(display_font, info_rect.position + Vector2(70, 29), "%s%s %s" % [tag_prefix, _tower_display_name(t), lv_str], HORIZONTAL_ALIGNMENT_LEFT, 245, 16, title_col)
        if kind == "beacon":
            var bv := _beacon_aura_values(t)
            draw_string(display_font, info_rect.position + Vector2(290, 29), "버프 대상 %d기" % int(t.get("buffed_targets", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 192, 14, Color("82ffe0"))
            var crit_txt := " | 치명 +%d%%" % int(round(float(bv["crit"]) * 100.0)) if float(bv["crit"]) > 0.0 else ""
            draw_string(ui_font, info_rect.position + Vector2(70, 52), "오라 %.0f | 공격 +%d%% | 연사 +%d%%%s" % [_effective_range(t), int(round(float(bv["dmg"]) * 100.0)), int(round(float(bv["rate"]) * 100.0)), crit_txt], HORIZONTAL_ALIGNMENT_LEFT, 412, 13, Color("d8eaf8"))
        else:
            var t_dmg := float(t.get("total_damage", 0.0))
            var share := int(round((t_dmg / total_damage_dealt) * 100.0)) if total_damage_dealt > 0.0 else 0
            draw_string(display_font, info_rect.position + Vector2(290, 29), "딜량 %s (%d%%)" % [_format_int(int(round(t_dmg))), share], HORIZONTAL_ALIGNMENT_RIGHT, 192, 14, Color("ffe678"))
            draw_string(ui_font, info_rect.position + Vector2(70, 52), "공격 %.0f | 사거리 %.0f | 연사 %.2f초 | 치명 %.0f%%" % [_effective_damage(t), _effective_range(t), _effective_cooldown(t), _effective_crit_chance(t) * 100.0], HORIZONTAL_ALIGNMENT_LEFT, 412, 13, Color("d8eaf8"))

        var syn_names: Array = t.get("syn_names", [])
        if not syn_names.is_empty():
            draw_string(ui_font, info_rect.position + Vector2(70, 73), "시너지: %s" % ", ".join(syn_names), HORIZONTAL_ALIGNMENT_LEFT, 412, 13, Color("70f3ff"))
        elif is_evo:
            draw_string(ui_font, info_rect.position + Vector2(70, 73), "각성 효과: %s" % String(GameData.EVOLUTIONS[kind]["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 412, 13, Color("ffe885"))
        else:
            draw_string(ui_font, info_rect.position + Vector2(70, 73), "인접 노드에 다른 포탑 배치 시 시너지 활성화", HORIZONTAL_ALIGNMENT_LEFT, 412, 13, Color("92b3d1"))
        if is_evo and not syn_names.is_empty():
            draw_string(ui_font, info_rect.position + Vector2(70, 92), "각성: %s" % String(GameData.EVOLUTIONS[kind]["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 412, 12, Color("ffe885"))

        var up_text := "[U] 출력 강화 (%d E)" % _upgrade_cost(level)
        var up_col := Color("225a7a")
        if level >= GameData.MAX_TOWER_LEVEL:
            if is_evo:
                up_text = "[U] 오버클럭 +%d (%d E)" % [oc + 1, _overclock_cost(oc)]
                up_col = Color("8a5a1e")
            else:
                up_text = "최대 출력 (각성 필요)"
                up_col = Color("2a3448")
        _draw_btn(_upgrade_button_rect(), up_text, up_col, 14, level >= GameData.MAX_TOWER_LEVEL and is_evo)
        _draw_btn(_sell_button_rect(), "해체 (75% 회수)", Color("733346"), 15, false)
    else:
        draw_string(display_font, info_rect.position + Vector2(18, 32), "전술 가이드  ·  활성 시너지 링크 %d개" % synergy_links.size(), HORIZONTAL_ALIGNMENT_LEFT, 460, 15, Color("70f3ff"))
        draw_string(ui_font, info_rect.position + Vector2(18, 62), "• 각성 포탑 Lv.5 이후 [U] 무한 오버클럭 가능", HORIZONTAL_ALIGNMENT_LEFT, 460, 14, Color("ffe885"))
        draw_string(ui_font, info_rect.position + Vector2(18, 88), "• 위성 드론(%d기): 코어 공전 · 포격탄 자동 요격" % drone_count, HORIZONTAL_ALIGNMENT_LEFT, 460, 14, Color("66ffe3"))
        draw_string(ui_font, info_rect.position + Vector2(18, 116), "• 다음 우주 이상현상 예정: WAVE %d" % next_anomaly_wave, HORIZONTAL_ALIGNMENT_LEFT, 460, 14, Color("ffb84d"))

    var emp_rect := _emp_button_rect()
    var emp_ready := wave_active and emp_cooldown_left <= 0.0
    var emp_ratio := 1.0 - clampf(emp_cooldown_left / maxf(0.1, emp_cooldown), 0.0, 1.0)
    draw_rect(emp_rect, Color("101d33"), true)
    draw_rect(Rect2(emp_rect.position, Vector2(emp_rect.size.x * emp_ratio, emp_rect.size.y)), Color("1b5d78") if emp_ready else Color("19314d"), true)
    draw_rect(emp_rect, Color("64e8ff") if emp_ready else Color("3b5c7d"), false, 2.0 if emp_ready else 1.2)
    var emp_label := "[Q] 코어 EMP 충격파 — 발동 가능!" if emp_ready else (
        "[Q] 코어 EMP 충격파 — 충전 중 (%.1f초)" % emp_cooldown_left if wave_active else "[Q] 코어 EMP 충격파 (전투 중 발동)"
    )
    draw_string(display_font, emp_rect.position + Vector2(16, 25), emp_label, HORIZONTAL_ALIGNMENT_LEFT, emp_rect.size.x - 32, 15, Color("eefdff") if emp_ready else Color("a8c6de"))
    draw_string(ui_font, emp_rect.position + Vector2(16, 47), "반경 %.0f · 마비 %.1f초 · 포격탄 요격 · 쿨 %.1f초" % [emp_radius, emp_stun, emp_cooldown], HORIZONTAL_ALIGNMENT_LEFT, emp_rect.size.x - 32, 12, Color("8fdbf0"))

    var rep_cost := _core_repair_cost()
    var can_repair := core_hp < max_core_hp and energy >= rep_cost
    var rep_label := "[E] 코어 수복 +4 (%d E)" % rep_cost if core_hp < max_core_hp else "[E] 코어 무결성 최대"
    _draw_btn(_repair_button_rect(), rep_label, Color("1d6658") if can_repair else Color("1c293d"), 13, false)

    var od_cost := _overdrive_cost()
    var od_label := "[F] 오버드라이브 가동 중!" if overdrive_active else "[F] 1W 오버드라이브 (%d E)" % od_cost
    var od_col := Color("9e6b1d") if overdrive_active else (Color("6e4a1b") if energy >= od_cost else Color("1c293d"))
    _draw_btn(_overdrive_button_rect(), od_label, od_col, 13, overdrive_active)

    draw_string(display_font, Vector2(x, 714), "시뮬레이션 속도", HORIZONTAL_ALIGNMENT_LEFT, 240, 13, Color("9ec0e0"))
    for s_idx in range(3):
        var active := (game_speed == s_idx + 1)
        _draw_btn(_speed_button_rect(s_idx), "%d×" % (s_idx + 1), Color("286c8a") if active else Color("17263d"), 16, active)

    var start_label := "웨이브 %d 가동 (Space)" % (wave + 1)
    var start_color := Color("1f7568")
    if wave_active:
        start_label = "관제 재개 (Space)" if paused else "일시 정지 (남은 적: %d)" % (spawn_queue.size() + enemies.size())
        start_color = Color("5e4278")
    _draw_btn(_start_button_rect(), start_label, start_color, 19, true)

    var meta_btn_color := Color("41336b") if not wave_active else Color("1d2436")
    _draw_btn(_meta_button_rect(), "[M] 영구 연구소 (%d D)" % meta.meta_data, meta_btn_color, 15, false)
    _draw_btn(_codex_button_rect(), "[G] 시너지 도감", Color("1d4f6b"), 15, false)

    var stat_rect := Rect2(x, 894, 496, 158)
    draw_rect(stat_rect, Color("0c1324"), true)
    draw_rect(stat_rect, Color("264060"), false, 1.2)
    draw_string(display_font, stat_rect.position + Vector2(16, 26), "누적 작전 + 영구 연구 보너스", HORIZONTAL_ALIGNMENT_LEFT, 464, 15, Color("ffe074"))
    draw_string(ui_font, stat_rect.position + Vector2(16, 56), "공격력 ×%.2f   |   연사 ×%.2f   |   사거리 ×%.2f" % [global_dmg_mult, global_rate_mult, global_range_mult], HORIZONTAL_ALIGNMENT_LEFT, 464, 14, Color("d4e8fa"))
    draw_string(ui_font, stat_rect.position + Vector2(16, 84), "치명타 %.0f%% (×%.1f)   |   넉백 ×%.2f   |   처치 +%dE" % [(GameData.CRIT_CHANCE + bonus_crit_chance) * 100.0, GameData.CRIT_MULT + bonus_crit_mult, global_kb_mult, bonus_kill_energy], HORIZONTAL_ALIGNMENT_LEFT, 464, 14, Color("b8d5ef"))
    draw_string(ui_font, stat_rect.position + Vector2(16, 112), "위성 드론 %d/%d기 (화력 ×%.2f · 요격 %d발)" % [drone_count, GameData.MAX_DRONE_COUNT, drone_dmg_mult, total_intercepts], HORIZONTAL_ALIGNMENT_LEFT, 464, 14, Color("66ffe3"))
    var env_status := "이상현상: %s" % String(GameData.ANOMALIES[active_anomaly_id]["name"]) if active_anomaly_id != "" else "다음 이상현상 예정: WAVE %d" % next_anomaly_wave
    var env_col: Color = GameData.ANOMALIES[active_anomaly_id]["color"] if active_anomaly_id != "" else Color("9ec0e0")
    draw_string(ui_font, stat_rect.position + Vector2(16, 140), env_status, HORIZONTAL_ALIGNMENT_LEFT, 464, 13, env_col)

func _draw_codex_overlay() -> void:
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    draw_rect(Rect2(Vector2.ZERO, Vector2(w, GameData.SCREEN_HEIGHT)), Color(0.015, 0.025, 0.06, 0.93), true)

    draw_string(display_font, Vector2(0, 82), "ASTRAL AEGIS 전술 도감 — 15종 시너지 & 6종 각성", HORIZONTAL_ALIGNMENT_CENTER, w, 32, Color("edf8ff"))
    draw_string(ui_font, Vector2(0, 118), "인접 도킹 노드(145px 이내)에 서로 다른 포탑을 배치하면 양쪽 포탑 모두 시너지 버프를 받습니다.", HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color("9ec4e6"))

    var syn_order := [
        "sentry+tesla",  "prism+sentry",   "cryo+sentry",
        "cryo+tesla",    "prism+tesla",    "cryo+prism",
        "beacon+sentry", "beacon+tesla",   "beacon+prism",
        "beacon+cryo",   "gravity+sentry", "gravity+tesla",
        "gravity+prism", "cryo+gravity",   "beacon+gravity"
    ]
    var card_w := 400.0
    var card_h := 74.0
    var gap_x := 18.0
    var gap_y := 10.0
    var total_w := card_w * 3.0 + gap_x * 2.0
    var start_x := (w - total_w) * 0.5
    var start_y := 146.0

    for idx in range(syn_order.size()):
        var skey := String(syn_order[idx])
        var sdef: Dictionary = GameData.SYNERGIES[skey]
        var parts := skey.split("+")
        var type_a := parts[0]
        var type_b := parts[1]
        var col_i := idx % 3
        var row_i := int(idx / 3)
        var rect := Rect2(start_x + float(col_i) * (card_w + gap_x), start_y + float(row_i) * (card_h + gap_y), card_w, card_h)
        var col: Color = sdef["color"]
        var is_active := (not title_screen_open) and _is_synergy_active(skey)

        draw_rect(rect, Color("14243c") if is_active else Color("0d1628"), true)
        draw_rect(Rect2(rect.position, Vector2(4.0, rect.size.y)), col, true)
        draw_rect(rect, col if is_active else Color("2b4363"), false, 2.0 if is_active else 1.1)

        draw_texture_rect(GameData.TOWER_TEXTURES[type_a], Rect2(rect.position + Vector2(12, 18), Vector2(36, 36)), false)
        draw_string(display_font, rect.position + Vector2(50, 42), "+", HORIZONTAL_ALIGNMENT_CENTER, 16, 16, Color("9ab8d6"))
        draw_texture_rect(GameData.TOWER_TEXTURES[type_b], Rect2(rect.position + Vector2(68, 18), Vector2(36, 36)), false)

        draw_string(display_font, rect.position + Vector2(114, 26), String(sdef["name"]), HORIZONTAL_ALIGNMENT_LEFT, 200, 16, col)
        var pair_label := "%s + %s" % [String(GameData.TOWERS[type_a]["name"]), String(GameData.TOWERS[type_b]["name"])]
        draw_string(ui_font, rect.position + Vector2(114, 44), pair_label, HORIZONTAL_ALIGNMENT_LEFT, 270, 12, Color("a9c7e4"))
        draw_string(display_font, rect.position + Vector2(114, 64), String(sdef["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 270, 13, Color("f0f8ff"))

        if is_active:
            var active_rect := Rect2(rect.position + Vector2(rect.size.x - 66, 9), Vector2(56, 20))
            draw_rect(active_rect, Color("1a5c54"), true)
            draw_rect(active_rect, Color("5ef2c8"), false, 1.1)
            draw_string(display_font, active_rect.position + Vector2(0, 14), "활성", HORIZONTAL_ALIGNMENT_CENTER, active_rect.size.x, 11, Color("b8fff0"))

    draw_string(display_font, Vector2(start_x, 594), "각성 진화 도감  (같은 종류·레벨 2기 합체 시 각성 · Lv.5 이후 무한 오버클럭 해금)", HORIZONTAL_ALIGNMENT_LEFT, total_w, 16, Color("ffe074"))
    var evo_w := 196.0
    var evo_h := 130.0
    var evo_gap := 12.0
    var evo_y := 612.0
    for i in range(GameData.TOWER_ORDER.size()):
        var kind := String(GameData.TOWER_ORDER[i])
        var evo: Dictionary = GameData.EVOLUTIONS[kind]
        var col: Color = evo["color"]
        var rect := Rect2(start_x + float(i) * (evo_w + evo_gap), evo_y, evo_w, evo_h)

        draw_rect(rect, Color("0e172a"), true)
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4.0)), col, true)
        draw_rect(rect, Color("304b6e"), false, 1.1)

        draw_texture_rect(GameData.TOWER_TEXTURES[kind], Rect2(rect.position + Vector2(10, 14), Vector2(36, 36)), false, col.lightened(0.32))
        draw_string(ui_font, rect.position + Vector2(52, 28), "%s ×2" % String(GameData.TOWERS[kind]["name"]), HORIZONTAL_ALIGNMENT_LEFT, evo_w - 60, 11, Color("9ebcd8"))
        draw_string(display_font, rect.position + Vector2(52, 48), String(evo["name"]), HORIZONTAL_ALIGNMENT_LEFT, evo_w - 60, 14, col)
        draw_line(rect.position + Vector2(10, 62), rect.position + Vector2(evo_w - 10, 62), Color(col.r, col.g, col.b, 0.30), 1.0)
        draw_multiline_string(ui_font, rect.position + Vector2(10, 84), String(evo["desc"]), HORIZONTAL_ALIGNMENT_LEFT, evo_w - 20, 12, 3, Color("dcecfb"))

    _draw_btn(_codex_close_rect(), "도감 닫기 (ESC / G)", Color("285075"), 17, false)

func _draw_research_card_overlay() -> void:
    draw_rect(Rect2(Vector2.ZERO, Vector2(GameData.ARENA_WIDTH, GameData.SCREEN_HEIGHT)), Color(0.015, 0.025, 0.06, 0.86), true)
    draw_string(display_font, Vector2(0, 246), "WAVE %d 방어 성공 — 연구 프로토콜 선택" % wave, HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 34, Color("eef8ff"))
    draw_string(ui_font, Vector2(0, 286), "카드 1장을 선택해 이번 작전의 궤도 시스템을 강화하세요. (클릭 또는 키 1–3)", HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 17, Color("a5c7e6"))

    var mpos := get_global_mouse_position()
    for i in range(card_choices.size()):
        var card: Dictionary = card_choices[i]
        var rect := _card_rect(i)
        var hovered := rect.has_point(mpos)
        var col: Color = card["color"]
        draw_rect(rect, Color("162640") if hovered else Color("0e182b"), true)
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), col, true)
        draw_rect(rect, col.lightened(0.2) if hovered else col.darkened(0.25), false, 2.5 if hovered else 1.5)

        draw_string(display_font, rect.position + Vector2(22, 40), "[%d]  %s" % [i + 1, String(card["tag"])], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44, 14, col)
        draw_string(display_font, rect.position + Vector2(22, 84), String(card["title"]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44, 23, Color("ffffff"))
        draw_line(rect.position + Vector2(22, 104), rect.position + Vector2(rect.size.x - 22, 104), Color(col.r, col.g, col.b, 0.35), 1.0)
        draw_multiline_string(ui_font, rect.position + Vector2(22, 142), String(card["desc"]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44, 18, 4, Color("dcecfb"))
        draw_string(display_font, rect.position + Vector2(0, rect.size.y - 24), "클릭하여 적용", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, col if hovered else Color("82a7c7"))

    var reroll_cost := _card_reroll_cost()
    var can_reroll := energy >= reroll_cost
    var reroll_label := "[R] 카드 리롤 (%d E)  ·  보유 %d E" % [reroll_cost, energy]
    _draw_btn(_card_reroll_rect(), reroll_label, Color("2a5878") if can_reroll else Color("1d273b"), 17, can_reroll)

func _draw_meta_upgrade_cards() -> void:
    var mpos := get_global_mouse_position()
    for i in range(GameData.META_UPGRADES.size()):
        var info: Dictionary = GameData.META_UPGRADES[i]
        var key := String(info["key"])
        var lv := meta.get_level(key)
        var cost := meta.get_cost(key)
        var is_max := lv >= MetaStore.MAX_META_LEVEL
        var can_buy := (not is_max) and meta.meta_data >= cost
        var rect := _meta_card_rect(i)
        var hovered := rect.has_point(mpos)
        var col: Color = info["color"]

        draw_rect(rect, Color("182640") if hovered else Color("0e172a"), true)
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, 5)), col, true)
        draw_rect(rect, col if (hovered and can_buy) else Color("345073"), false, 2.2 if hovered else 1.4)

        draw_string(display_font, rect.position + Vector2(18, 38), String(info["title"]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36, 20, Color("ffffff"))
        draw_string(display_font, rect.position + Vector2(18, 66), "Lv.%d / %d" % [lv, MetaStore.MAX_META_LEVEL], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36, 15, col)
        draw_multiline_string(ui_font, rect.position + Vector2(18, 100), String(info["desc"]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36, 15, 3, Color("d2e4f7"))

        var btn_rect := Rect2(rect.position + Vector2(18, rect.size.y - 54), Vector2(rect.size.x - 36, 38))
        var btn_label := "최대 강화 완료" if is_max else "강화 (%d D)" % cost
        var btn_col := Color("1e6e60") if can_buy else Color("232d42")
        _draw_btn(btn_rect, btn_label, btn_col, 15, can_buy)

func _draw_meta_lab_overlay() -> void:
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    draw_rect(Rect2(Vector2.ZERO, Vector2(w, GameData.SCREEN_HEIGHT)), Color(0.015, 0.025, 0.06, 0.90), true)
    draw_string(display_font, Vector2(0, 256), "ASTRAL AEGIS 영구 연구소 (META LAB)", HORIZONTAL_ALIGNMENT_CENTER, w, 36, Color("edf8ff"))
    draw_string(ui_font, Vector2(0, 304), "보유 연구 데이터: %d D   |   최고 도달: WAVE %d   |   최고 격파: %d기" % [meta.meta_data, meta.best_wave, meta.best_kills], HORIZONTAL_ALIGNMENT_CENTER, w, 19, Color("cbb8ff"))
    draw_string(ui_font, Vector2(0, 338), "영구 연구는 재시작 후에도 계속 유지됩니다.", HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color("99bce0"))
    _draw_meta_upgrade_cards()
    _draw_btn(_meta_close_rect(), "돌아가기 (ESC / M)", Color("2b4b6e"), 17, false)

func _draw_game_over() -> void:
    var d := _diff_def()
    draw_rect(Rect2(Vector2.ZERO, Vector2(GameData.ARENA_WIDTH, GameData.SCREEN_HEIGHT)), Color(0.015, 0.025, 0.06, 0.86), true)
    draw_string(display_font, Vector2(0, 212), "ORBITAL CORE BREACHED", HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 50, Color("ff5c82"))
    var record_tag := "  ★ NEW RECORD!" if last_run_new_best else ""
    draw_string(ui_font, Vector2(0, 266), "[%s] 도달: WAVE %d%s   |   격파: %s기   |   드론 요격: %d발" % [String(d["name"]), wave, record_tag, _format_int(total_kills), total_intercepts], HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 20, Color("e8f5ff"))
    var mvp := _get_mvp_tower()
    var mvp_str := "MVP: %s Lv.%d (%s)   |   " % [String(mvp["name"]), int(mvp["level"]), _format_int(int(round(float(mvp["damage"]))))] if int(mvp["level"]) > 0 else ""
    draw_string(ui_font, Vector2(0, 304), "%s획득 영구 데이터: +%d D (×%.1f)  ·  보유: %d D" % [mvp_str, last_run_earned, float(d["reward_mult"]), meta.meta_data], HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 18, Color("ffe074"))
    _draw_meta_upgrade_cards()
    draw_string(ui_font, Vector2(0, 702), "R 키: 같은 난이도 재시작   |   T 키: 타이틀로 돌아가기 (난이도 변경)", HORIZONTAL_ALIGNMENT_CENTER, GameData.ARENA_WIDTH, 20, Color("ffe694"))

func _draw_btn(rect: Rect2, label: String, color: Color, font_size: int, bold: bool = false) -> void:
    var hovered := rect.has_point(get_global_mouse_position())
    var fill := color.lightened(0.10) if hovered else color
    draw_rect(rect, fill, true)
    draw_rect(rect, color.lightened(0.32 if hovered else 0.22), false, 1.6 if hovered else 1.2)
    var f := display_font if bold else ui_font
    draw_string(f, rect.position + Vector2(0, rect.size.y * 0.65), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Color("ffffff"))

func _draw_notice() -> void:
    if notice_timer <= 0.0 or notice_text == "":
        return
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    draw_rect(Rect2(24, 1016, w - 48, 42), Color(0.04, 0.07, 0.14, 0.92), true)
    draw_rect(Rect2(24, 1016, w - 48, 42), Color(0.32, 0.56, 0.80, 0.55), false, 1.0)
    draw_string(ui_font, Vector2(44, 1044), notice_text, HORIZONTAL_ALIGNMENT_LEFT, w - 88, 17, Color("ffeaad"))

func _title_diff_rect(index: int) -> Rect2:
    var cx := GameData.SCREEN_WIDTH * 0.5
    return Rect2(cx - 360.0 + float(index) * 246.0, 474.0, 228.0, 56.0)

func _title_start_rect() -> Rect2:
    var cx := GameData.SCREEN_WIDTH * 0.5
    return Rect2(cx - 250.0, 580.0, 500.0, 66.0)

func _title_meta_rect() -> Rect2:
    var cx := GameData.SCREEN_WIDTH * 0.5
    return Rect2(cx - 250.0, 662.0, 500.0, 52.0)

func _title_codex_rect() -> Rect2:
    var cx := GameData.SCREEN_WIDTH * 0.5
    return Rect2(cx - 250.0, 730.0, 240.0, 46.0)

func _title_mute_rect() -> Rect2:
    var cx := GameData.SCREEN_WIDTH * 0.5
    return Rect2(cx + 10.0, 730.0, 240.0, 46.0)

func _victory_endless_rect() -> Rect2:
    var cx := GameData.ARENA_WIDTH * 0.5
    return Rect2(cx - 340.0, 626.0, 360.0, 62.0)

func _victory_restart_rect() -> Rect2:
    var cx := GameData.ARENA_WIDTH * 0.5
    return Rect2(cx + 40.0, 626.0, 300.0, 62.0)

func _mute_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 414.0, 14.0, 114.0, 28.0)

func _tower_button_rect(index: int) -> Rect2:
    var col := index % 2
    var row := int(index / 2)
    return Rect2(GameData.ARENA_WIDTH + 32.0 + float(col) * 254.0, 196.0 + float(row) * 66.0, 242.0, 58.0)

func _upgrade_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 50.0, 510.0, 220.0, 42.0)

func _sell_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 290.0, 510.0, 220.0, 42.0)

func _emp_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 32.0, 574.0, 496.0, 60.0)

func _repair_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 32.0, 646.0, 242.0, 48.0)

func _overdrive_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 286.0, 646.0, 242.0, 48.0)

func _speed_button_rect(index: int) -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 32.0 + float(index) * 170.0, 724.0, 156.0, 38.0)

func _start_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 32.0, 774.0, 496.0, 54.0)

func _meta_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 32.0, 840.0, 290.0, 42.0)

func _codex_button_rect() -> Rect2:
    return Rect2(GameData.ARENA_WIDTH + 332.0, 840.0, 196.0, 42.0)

func _card_rect(index: int) -> Rect2:
    var card_w := 350.0
    var card_h := 296.0
    var gap := 34.0
    var total_w := card_w * 3.0 + gap * 2.0
    var start_x := (float(GameData.ARENA_WIDTH) - total_w) * 0.5
    return Rect2(start_x + float(index) * (card_w + gap), 336.0, card_w, card_h)

func _card_reroll_rect() -> Rect2:
    return Rect2((float(GameData.ARENA_WIDTH) - 380.0) * 0.5, 668.0, 380.0, 52.0)

func _meta_card_rect(index: int) -> Rect2:
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    var card_w := 296.0
    var card_h := 234.0
    var gap := 24.0
    var total_w := card_w * 4.0 + gap * 3.0
    var start_x := (w - total_w) * 0.5
    return Rect2(start_x + float(index) * (card_w + gap), 392.0, card_w, card_h)

func _meta_close_rect() -> Rect2:
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    return Rect2((w - 320.0) * 0.5, 676.0, 320.0, 54.0)

func _codex_close_rect() -> Rect2:
    var w := float(GameData.SCREEN_WIDTH if title_screen_open else GameData.ARENA_WIDTH)
    return Rect2((w - 320.0) * 0.5, 766.0, 320.0, 52.0)