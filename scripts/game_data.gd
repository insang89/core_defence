class_name GameData
extends RefCounted

const SCREEN_WIDTH := 1920
const SCREEN_HEIGHT := 1080
const ARENA_WIDTH := 1360
const ARENA_CENTER := Vector2(680.0, 540.0)

const CORE_RADIUS := 52.0
const SLOT_RADIUS := 24.0
const INNER_RING_RADIUS := 126.0
const INNER_RING_COUNT := 6
const MID_RING_RADIUS := 232.0
const MID_RING_COUNT := 12
const OUTER_RING_RADIUS := 340.0
const OUTER_RING_COUNT := 18
const SPAWN_RADIUS := 780.0
const SYNERGY_LINK_DIST := 145.0

const VICTORY_WAVE := 20
const VICTORY_META_BONUS := 20

const DIFFICULTY_ORDER := ["normal", "hard", "overdrive"]
const DIFFICULTIES := {
    "normal": {
        "name": "일반",
        "tag": "NORMAL",
        "desc": "표준 궤도 방어 · 적 스펙 1.0× · 영구 데이터 보상 1.0×",
        "color": Color("64e3ff"),
        "hp_mult": 1.00,
        "speed_mult": 1.00,
        "count_mult": 1.00,
        "reward_mult": 1.0
    },
    "hard": {
        "name": "하드",
        "tag": "HARD",
        "desc": "적 체력 1.35× · 이속 1.12× · 물량 1.15× · 영구 데이터 1.5×",
        "color": Color("ffaa5c"),
        "hp_mult": 1.35,
        "speed_mult": 1.12,
        "count_mult": 1.15,
        "reward_mult": 1.5
    },
    "overdrive": {
        "name": "오버드라이브",
        "tag": "OVERDRIVE",
        "desc": "적 체력 1.80× · 이속 1.24× · 물량 1.30× · 영구 데이터 2.2×",
        "color": Color("ff5c8a"),
        "hp_mult": 1.80,
        "speed_mult": 1.24,
        "count_mult": 1.30,
        "reward_mult": 2.2
    }
}

const ANOMALY_ORDER := ["solar_wind", "dark_matter", "ion_nebula", "gravity_rift", "emp_storm"]
const ANOMALIES := {
    "solar_wind": {
        "name": "태양풍 폭풍",
        "tag": "SOLAR WIND",
        "desc": "포탑·드론 연사 +22%  |  적 이동속도 +18%",
        "color": Color("ffb84d")
    },
    "dark_matter": {
        "name": "암흑물질 유입",
        "tag": "DARK MATTER",
        "desc": "처치 에너지 획득 +65%  |  적 체력 +15%",
        "color": Color("c57bff")
    },
    "ion_nebula": {
        "name": "이온 성운",
        "tag": "ION NEBULA",
        "desc": "포탑·드론 치명타 +14%  |  모든 적 방어막 부여·강화",
        "color": Color("64f0ff")
    },
    "gravity_rift": {
        "name": "중력 균열",
        "tag": "GRAVITY RIFT",
        "desc": "적 이동속도 -18%  |  포탑·드론 사거리 -12%",
        "color": Color("9b8cff")
    },
    "emp_storm": {
        "name": "자기장 폭풍",
        "tag": "EMP STORM",
        "desc": "코어 EMP 충전 2배  |  7.5초마다 무작위 포탑 2기 교란",
        "color": Color("ff79c6")
    }
}

const MAX_CORE_HP := 30
const START_ENERGY := 165
const MAX_TOWER_LEVEL := 5
const UPGRADE_COST_BASE := 32
const REFUND_RATE := 0.75
const CRIT_CHANCE := 0.09
const CRIT_MULT := 1.75

const EMP_BASE_COOLDOWN := 18.0
const EMP_BASE_RADIUS := 360.0
const EMP_BASE_DAMAGE := 45.0
const EMP_BASE_KNOCKBACK := 75.0
const EMP_BASE_STUN := 1.4
const MAX_KB_MULT := 1.55
const TOWER_STUN_IMMUNITY := 1.2

const DRONE_ORBIT_RADIUS := 88.0
const DRONE_BASE_SPEED := 1.45
const DRONE_BASE_RANGE := 215.0
const DRONE_BASE_DAMAGE := 9.0
const DRONE_BASE_COOLDOWN := 0.72
const MAX_DRONE_COUNT := 6

const BOSS_JAM_INTERVAL := 5.6
const BOSS_JAM_RADIUS := 250.0
const BOSS_JAM_DURATION := 1.7

const CUSTOM_FONT_PATH := "res://assets/fonts/game_font.ttf"

const FLOOR_TEXTURE: Texture2D = preload("res://assets/sprites/floor_tile.png")
const CORE_TEXTURE: Texture2D  = preload("res://assets/sprites/core_reactor.png")
const SLOT_TEXTURE: Texture2D  = preload("res://assets/sprites/slot_pad.png")

const TOWER_TEXTURES := {
    "sentry":  preload("res://assets/sprites/tower_sentry.png"),
    "tesla":   preload("res://assets/sprites/tower_tesla.png"),
    "prism":   preload("res://assets/sprites/tower_prism.png"),
    "cryo":    preload("res://assets/sprites/tower_cryo.png"),
    "beacon":  preload("res://assets/sprites/tower_beacon.png"),
    "gravity": preload("res://assets/sprites/tower_gravity.png")
}

const ENEMY_TEXTURES := {
    "phantom":   preload("res://assets/sprites/enemy_phantom.png"),
    "blinker":   preload("res://assets/sprites/enemy_blinker.png"),
    "monolith":  preload("res://assets/sprites/enemy_monolith.png"),
    "artillery": preload("res://assets/sprites/enemy_artillery.png"),
    "boss":      preload("res://assets/sprites/enemy_boss.png")
}

const BGM_AMBIENT: AudioStream = preload("res://assets/audio/bgm_ambient.wav")
const BGM_COMBAT: AudioStream  = preload("res://assets/audio/bgm_combat.wav")

const SFX := {
    "sentry":  preload("res://assets/audio/shot_sentry.wav"),
    "tesla":   preload("res://assets/audio/shot_tesla.wav"),
    "prism":   preload("res://assets/audio/shot_prism.wav"),
    "cryo":    preload("res://assets/audio/shot_cryo.wav"),
    "gravity": preload("res://assets/audio/shot_gravity.wav"),
    "pop":     preload("res://assets/audio/enemy_pop.wav"),
    "place":   preload("res://assets/audio/ui_place.wav"),
    "boss":    preload("res://assets/audio/alarm_boss.wav"),
    "emp":     preload("res://assets/audio/emp_blast.wav"),
    "merge":   preload("res://assets/audio/merge_evo.wav")
}

const TOWER_ORDER := ["sentry", "tesla", "prism", "cryo", "beacon", "gravity"]

const TOWERS := {
    "sentry": {
        "name": "레일 센트리",
        "code": "ORBITAL RAIL",
        "desc": "단일 탄환 · 약한 넉백",
        "color": Color("64e3ff"),
        "cost": 45,
        "damage": 14.5,
        "cooldown": 0.60,
        "range": 285.0,
        "knockback": 8.0
    },
    "tesla": {
        "name": "이온 아크",
        "code": "ION ARC-03",
        "desc": "3기 연쇄 · 실드 1.5배",
        "color": Color("ffaa66"),
        "cost": 60,
        "damage": 10.5,
        "cooldown": 0.94,
        "range": 230.0,
        "knockback": 0.0,
        "targets": 3
    },
    "prism": {
        "name": "아스트랄 랜스",
        "code": "ASTRAL LANCE",
        "desc": "장거리 관통 · 포격 저격",
        "color": Color("ffe074"),
        "cost": 80,
        "damage": 32.0,
        "cooldown": 1.52,
        "range": 430.0,
        "knockback": 5.0
    },
    "cryo": {
        "name": "성운 크라이오",
        "code": "NEBULA CRYO",
        "desc": "광역 둔화 + 냉각 피해",
        "color": Color("c29bff"),
        "cost": 70,
        "damage": 10.5,
        "cooldown": 1.12,
        "range": 275.0,
        "knockback": 0.0,
        "splash": 86.0,
        "slow": 1.65
    },
    "beacon": {
        "name": "지원 비콘",
        "code": "BOOST BEACON",
        "desc": "주변 아군 공격·연사 증폭",
        "color": Color("5ef2c8"),
        "cost": 75,
        "damage": 0.0,
        "cooldown": 1.0,
        "range": 155.0,
        "knockback": 0.0,
        "aura_dmg": 0.18,
        "aura_rate": 0.12
    },
    "gravity": {
        "name": "중력 우물",
        "code": "GRAV WELL",
        "desc": "적 끌어모음 + 광역 피해",
        "color": Color("f07aff"),
        "cost": 85,
        "damage": 10.0,
        "cooldown": 1.55,
        "range": 310.0,
        "knockback": 0.0,
        "pull_radius": 115.0,
        "pull_force": 52.0
    }
}

const EVOLUTIONS := {
    "sentry": {
        "id": "hyper_rail",
        "name": "하이퍼 레일",
        "desc": "착탄 충격파(45%) + 넉백 보강",
        "color": Color("7cf4ff"),
        "dmg_mult": 1.70,
        "cd_mult": 0.80,
        "range_bonus": 38.0,
        "splash": 56.0
    },
    "tesla": {
        "id": "storm_coil",
        "name": "플라스마 폭풍",
        "desc": "4기 연쇄 · 실드 1.5배 + 0.25초 감전",
        "color": Color("ffc57a"),
        "dmg_mult": 1.60,
        "cd_mult": 0.85,
        "range_bonus": 34.0,
        "targets": 4,
        "stun": 0.25
    },
    "prism": {
        "id": "singularity_beam",
        "name": "특이점 분광포",
        "desc": "광폭 관통 · 중장갑/보스 +30%",
        "color": Color("fff296"),
        "dmg_mult": 1.75,
        "cd_mult": 0.87,
        "range_bonus": 52.0,
        "heavy_mult": 1.30
    },
    "cryo": {
        "id": "absolute_zero",
        "name": "절대영도 코어",
        "desc": "광역 확대 + 0.5초 순간 동결",
        "color": Color("dfbeff"),
        "dmg_mult": 1.55,
        "cd_mult": 0.85,
        "range_bonus": 38.0,
        "splash_mult": 1.38,
        "freeze": 0.50,
        "slow": 2.3
    },
    "beacon": {
        "id": "hyper_beacon",
        "name": "초공간 증폭기",
        "desc": "오라 확장 · 증폭 1.45배 + 치명 +8%",
        "color": Color("82ffe0"),
        "dmg_mult": 1.0,
        "cd_mult": 1.0,
        "range_bonus": 55.0,
        "aura_mult": 1.45,
        "aura_crit": 0.08
    },
    "gravity": {
        "id": "blackhole",
        "name": "블랙홀 특이점",
        "desc": "1.6초 잔류 블랙홀 · 지속 흡인 피해",
        "color": Color("ff9eff"),
        "dmg_mult": 1.65,
        "cd_mult": 0.86,
        "range_bonus": 42.0,
        "pull_mult": 1.35,
        "well_duration": 1.6
    }
}

const SYNERGIES := {
    "sentry+tesla":   {"name": "과전류 탄도",   "desc": "연사 +12%",               "color": Color("70f3ff"), "dmg": 0.0,  "rate": 0.12, "range": 0.0,  "crit": 0.0},
    "prism+sentry":   {"name": "성간 조준",     "desc": "사거리 +12% · 치명 +5%",  "color": Color("ffe97f"), "dmg": 0.0,  "rate": 0.0,  "range": 0.12, "crit": 0.05},
    "cryo+sentry":    {"name": "파쇄 탄두",     "desc": "공격력 +15%",             "color": Color("82d8ff"), "dmg": 0.15, "rate": 0.0,  "range": 0.0,  "crit": 0.0},
    "cryo+tesla":     {"name": "초전도 회로",   "desc": "공격 +12% · 연사 +10%",   "color": Color("c7a4ff"), "dmg": 0.12, "rate": 0.10, "range": 0.0,  "crit": 0.0},
    "prism+tesla":    {"name": "고압 집속",     "desc": "공격력 +16%",             "color": Color("ffb86c"), "dmg": 0.16, "rate": 0.0,  "range": 0.0,  "crit": 0.0},
    "cryo+prism":     {"name": "열충격 파열",   "desc": "공격 +12% · 치명 +6%",    "color": Color("f3a6ff"), "dmg": 0.12, "rate": 0.0,  "range": 0.0,  "crit": 0.06},
    "beacon+sentry":  {"name": "전술 지휘",     "desc": "공격 +12% · 사거리 +10%", "color": Color("6ef7d8"), "dmg": 0.12, "rate": 0.0,  "range": 0.10, "crit": 0.0},
    "beacon+tesla":   {"name": "공명 증폭",     "desc": "연사 +14% · 치명 +4%",    "color": Color("9effb8"), "dmg": 0.0,  "rate": 0.14, "range": 0.0,  "crit": 0.04},
    "beacon+prism":   {"name": "궤도 동기화",   "desc": "공격 +14% · 치명 +6%",    "color": Color("d8ff8a"), "dmg": 0.14, "rate": 0.0,  "range": 0.0,  "crit": 0.06},
    "beacon+cryo":    {"name": "절대 냉각망",   "desc": "사거리 +12% · 연사 +10%", "color": Color("8cf0ff"), "dmg": 0.0,  "rate": 0.10, "range": 0.12, "crit": 0.0},
    "gravity+sentry": {"name": "중력 가속탄",   "desc": "공격력 +16%",             "color": Color("a6b8ff"), "dmg": 0.16, "rate": 0.0,  "range": 0.0,  "crit": 0.0},
    "gravity+tesla":  {"name": "자기장 폭풍",   "desc": "공격 +10% · 연사 +12%",   "color": Color("ff9cd6"), "dmg": 0.10, "rate": 0.12, "range": 0.0,  "crit": 0.0},
    "gravity+prism":  {"name": "사건의 지평선", "desc": "공격 +18% · 치명 +5%",    "color": Color("ffd49e"), "dmg": 0.18, "rate": 0.0,  "range": 0.0,  "crit": 0.05},
    "cryo+gravity":   {"name": "영하 특이점",   "desc": "공격 +14% · 사거리 +10%", "color": Color("d4a6ff"), "dmg": 0.14, "rate": 0.0,  "range": 0.10, "crit": 0.0},
    "beacon+gravity": {"name": "시공 왜곡장",   "desc": "사거리 +15% · 연사 +12%", "color": Color("7effea"), "dmg": 0.0,  "rate": 0.12, "range": 0.15, "crit": 0.0}
}

static func synergy_key(type_a: String, type_b: String) -> String:
    if type_a == type_b:
        return ""
    return (type_a + "+" + type_b) if type_a < type_b else (type_b + "+" + type_a)

const ENEMIES := {
    "phantom":   {"name": "요격기",     "color": Color("ff5c82"), "radius": 16.0, "hp_mult": 1.0,  "shield_ratio": 0.0,  "speed": 76.0,  "reward": 5,  "core_dmg": 1},
    "blinker":   {"name": "돌격선",     "color": Color("54f2b8"), "radius": 14.0, "hp_mult": 0.65, "shield_ratio": 0.0,  "speed": 126.0, "reward": 5,  "core_dmg": 1},
    "monolith":  {"name": "실드 중장갑", "color": Color("ffb347"), "radius": 20.0, "hp_mult": 2.25, "shield_ratio": 0.38, "speed": 50.0,  "reward": 11, "core_dmg": 2},
    "artillery": {"name": "궤도 포격함", "color": Color("ff7060"), "radius": 18.0, "hp_mult": 1.25, "shield_ratio": 0.0,  "speed": 58.0,  "reward": 10, "core_dmg": 1, "stop_range": 395.0, "fire_interval": 4.6},
    "boss":      {"name": "레비아탄",   "color": Color("d58aff"), "radius": 34.0, "hp_mult": 11.0, "shield_ratio": 0.28, "speed": 39.0,  "reward": 55, "core_dmg": 5}
}

const META_UPGRADES := [
    {
        "key": "energy",
        "title": "초기 반응로 출력",
        "desc": "작전 시작 시 보유 에너지\n레벨당 +20 E 영구 증가",
        "color": Color("64e3ff")
    },
    {
        "key": "damage",
        "title": "궤도 화력 보정",
        "desc": "모든 포탑 및 EMP 공격력\n레벨당 +5% 영구 증가",
        "color": Color("ff936b")
    },
    {
        "key": "core_hp",
        "title": "다이슨 쉴드 보강",
        "desc": "중앙 코어 최대 무결성\n레벨당 +4 영구 증가",
        "color": Color("ff6b8b")
    },
    {
        "key": "emp_cd",
        "title": "EMP 급속 축전기",
        "desc": "코어 EMP 기본 쿨다운\n레벨당 -1.2초 영구 단축",
        "color": Color("c29bff")
    }
]

const RESEARCH_CARDS := [
    {
        "id": "dmg_all",
        "tag": "OFFENSE // ORBITAL",
        "title": "화력 증폭 프로토콜",
        "desc": "모든 궤도 포탑의 공격력이\n+13% 증가합니다.",
        "color": Color("ff805c")
    },
    {
        "id": "rate_all",
        "tag": "CYCLE // COOLING",
        "title": "극저온 냉각 순환",
        "desc": "모든 궤도 포탑의 연사 속도가\n+10% 빨라집니다.",
        "color": Color("64e3ff")
    },
    {
        "id": "range_all",
        "tag": "OPTICS // SENSOR",
        "title": "심우주 센서 확장",
        "desc": "모든 궤도 포탑의 사거리가\n+10% 증가합니다.",
        "color": Color("5ef2c8")
    },
    {
        "id": "crit_boost",
        "tag": "TARGET // LOCK",
        "title": "취약점 궤도 분석",
        "desc": "치명타 확률 +7% 및\n치명타 배율 +0.25× 증가합니다.",
        "color": Color("ffe074")
    },
    {
        "id": "drone_add",
        "tag": "CORE // SATELLITE",
        "title": "궤도 위성 드론 배치",
        "desc": "코어 주위를 공전하며 적과\n포격탄을 요격하는 드론 +1기 (최대 6)",
        "color": Color("66ffe3")
    },
    {
        "id": "drone_boost",
        "tag": "CORE // OVERCLOCK",
        "title": "위성 드론 오버클럭",
        "desc": "궤도 위성 드론의 공격력 +35%,\n연사·공전 속도 +20% 증가합니다.",
        "color": Color("70d8ff")
    },
    {
        "id": "emp_power",
        "tag": "CORE // OVERDRIVE",
        "title": "EMP 과부하 콘덴서",
        "desc": "코어 EMP 피해 +35%,\n충격파 반경 +45 증가합니다.",
        "color": Color("c29bff")
    },
    {
        "id": "emp_cd",
        "tag": "CORE // CAPACITOR",
        "title": "EMP 급속 재충전",
        "desc": "코어 EMP 쿨다운이 15% 줄고\n마비 시간이 +0.25초 늘어납니다.",
        "color": Color("82dcff")
    },
    {
        "id": "knockback",
        "tag": "KINETIC // PULSE",
        "title": "중력 충격파 보정",
        "desc": "모든 포탑과 EMP의 넉백 거리가\n+15% 증가합니다. (최대 ×1.55)",
        "color": Color("ffaa66")
    },
    {
        "id": "core_repair",
        "tag": "SHIELD // REGEN",
        "title": "코어 쉴드 긴급 복구",
        "desc": "코어 무결성을 +6 회복하고\n최대 무결성이 +2 증가합니다.",
        "color": Color("ff6b8b")
    },
    {
        "id": "bounty",
        "tag": "SALVAGE // CORE",
        "title": "잔해 에너지 회수",
        "desc": "적 함선 격파 시 획득하는\n에너지가 +1 E 증가합니다.",
        "color": Color("f8e68c")
    },
    {
        "id": "energy_grant",
        "tag": "SUPPLY // DROP",
        "title": "궤도 보급 캡슐",
        "desc": "즉시 에너지 +85 E를\n관제실로 보급받습니다.",
        "color": Color("74f2a8")
    }
]

const WAVE_LOGS := [
    "[궤도 통신 #01] 외곽 성운에서 미확인 보이드 함대 포착. 궤도 위성 드론과 3중 방어망을 가동합니다.",
    "[궤도 통신 #02] 장거리 레이더 교란 감지. 지원 비콘과 중력 우물로 화력망을 구축하십시오.",
    "[궤도 통신 #03] 고속 위상 돌격선(Blinker) 확인. 중력 우물로 적을 모아 일망타진하십시오.",
    "[궤도 통신 #04] 방어막을 두른 실드 중장갑 진입! 이온 아크(실드 1.5배)로 방어막을 먼저 파쇄하십시오.",
    "[긴급 경보 #05] 보이드 레비아탄 출현! 방어막 · EMP 교란 · 분열 편대에 대비하십시오.",
    "[궤도 통신 #06] 외곽에 정지해 코어를 포격하는 궤도 포격함 포착! 위성 드론으로 포격탄을 요격하십시오.",
    "[궤도 통신 #07] 인접 도킹 노드의 시너지 링크와 각성 진화를 극대화해 복합 편대를 막아내십시오.",
    "[궤도 통신 #08] 심우주 함대의 총공세가 시작됐습니다. 실드 파쇄와 원거리 차단을 병행하십시오."
]