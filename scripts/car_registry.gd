class_name CarRegistry
extends RefCounted

## The 17 vendor cars, generated from docs/CARS.md so the numbers cannot drift.
## axis is the axis the model is long on: "z" means it already points along -Z, "x" needs a 90 degree yaw.
const CARS := [
	{"id": "pueblo-74", "name": "Pueblo 74", "tier": "cheap", "price": 6500, "top": 96, "peak": 0.72, "grip": 0.90, "steer": 0.95, "tris": 1822, "model": "res://assets/cars/pueblo-74-retro-styled-model-d66b00e369af4d118c3310ab7156f7b5.glb", "scale": 1.0732, "axis": "x", "wheel": ""},
	{"id": "french-delivery-van", "name": "French Delivery Van", "tier": "cheap", "price": 7800, "top": 92, "peak": 0.70, "grip": 0.88, "steer": 0.94, "tris": 6963, "model": "res://assets/cars/french-delivery-van-low-poly-model-a350a422d200485ea57778dc42139edc.glb", "scale": 0.0315, "axis": "x", "wheel": "wheel_0"},
	{"id": "tanner-72", "name": "Tanner 72", "tier": "cheap", "price": 9500, "top": 104, "peak": 0.76, "grip": 0.91, "steer": 0.98, "tris": 3463, "model": "res://assets/cars/tanner-72-retro-styled-model-65fb7560bdad4f49b9aa19b9b5ea7162.glb", "scale": 0.8980, "axis": "z", "wheel": "Wheel_"},
	{"id": "graveler-84", "name": "Graveler 84", "tier": "cheap", "price": 12000, "top": 112, "peak": 0.80, "grip": 0.92, "steer": 1.00, "tris": 1627, "model": "res://assets/cars/graveler-84-retro-styled-model-d76303fb784442da861eefd3bf2f00b3.glb", "scale": 1.1000, "axis": "z", "wheel": "Wheel_"},
	{"id": "toyota-yaris-2009", "name": "Yaris 2009", "tier": "cheap", "price": 14500, "top": 132, "peak": 0.88, "grip": 1.00, "steer": 1.06, "tris": 2442, "model": "res://assets/cars/2009-toyota-yaris-8c66eb592afb4ea7872fc219a5c467e8.glb", "scale": 1.0476, "axis": "z", "wheel": ""},
	{"id": "casini-75", "name": "Casini 75", "tier": "cheap", "price": 15000, "top": 126, "peak": 0.85, "grip": 0.95, "steer": 1.02, "tris": 2907, "model": "res://assets/cars/casini-75-retro-styled-model-52d1fddd66ce4edfb360b09aa0a1b039.glb", "scale": 1.0476, "axis": "x", "wheel": "Wheel_"},
	{"id": "paragon-95", "name": "Paragon 95", "tier": "mid", "price": 24000, "top": 152, "peak": 1.00, "grip": 1.00, "steer": 1.00, "tris": 1677, "model": "res://assets/cars/paragon-95-retro-styled-model-8109fdf5b4104e3299fe1738e1a349d5.glb", "scale": 0.9778, "axis": "x", "wheel": "Wheel_"},
	{"id": "toyota-camry-2014", "name": "Camry 2014", "tier": "mid", "price": 28000, "top": 160, "peak": 1.02, "grip": 1.00, "steer": 1.02, "tris": 2354, "model": "res://assets/cars/2014-toyota-camry-se-2a34389e6ec94600953f367e91a251e4.glb", "scale": 0.8148, "axis": "z", "wheel": ""},
	{"id": "nevada-special-92", "name": "Nevada Special", "tier": "mid", "price": 30000, "top": 158, "peak": 1.05, "grip": 1.00, "steer": 1.00, "tris": 3313, "model": "res://assets/cars/nevada-special-92-retro-styled-model-f4ef1099f7de41d2a9867c6eae5d5275.glb", "scale": 0.8800, "axis": "x", "wheel": "Whell_"},
	{"id": "venom-90", "name": "Venom 90", "tier": "mid", "price": 34000, "top": 165, "peak": 1.08, "grip": 1.02, "steer": 0.98, "tris": 2174, "model": "res://assets/cars/venom-90-retro-styled-model-178014a09458423c9547712c6c09cd82.glb", "scale": 1.0000, "axis": "z", "wheel": "Wheels_"},
	{"id": "jeep-renegade-2016", "name": "Jeep Renegade", "tier": "mid", "price": 38000, "top": 150, "peak": 0.98, "grip": 1.04, "steer": 1.02, "tris": 4734, "model": "res://assets/cars/jeep-renegade-2016-192f7e81dce84c6780434f692a0f96c5.glb", "scale": 1.0476, "axis": "z", "wheel": ""},
	{"id": "slayer-exp-87", "name": "Slayer EXP", "tier": "mid", "price": 42000, "top": 168, "peak": 1.12, "grip": 1.03, "steer": 0.96, "tris": 3688, "model": "res://assets/cars/slayer-exp-87-low-poly-model-b0b9d847d9ce473d9bb2dbf1a5d25e49.glb", "scale": 0.8627, "axis": "x", "wheel": "Wheel_"},
	{"id": "tesla-model-3", "name": "Model 3", "tier": "expensive", "price": 150000, "top": 225, "peak": 1.30, "grip": 1.12, "steer": 1.02, "tris": 4330, "model": "res://assets/cars/vehicle-tesla-model-3-43512c27667f412297bced6b9857a735.glb", "scale": 0.0095, "axis": "z", "wheel": ""},
	{"id": "vaquero-80", "name": "Vaquero 80", "tier": "expensive", "price": 180000, "top": 240, "peak": 1.35, "grip": 1.10, "steer": 0.96, "tris": 2918, "model": "res://assets/cars/vaquero-80-retro-style-model-39b926a032364d4da170a1bd0deb7fb9.glb", "scale": 0.9565, "axis": "x", "wheel": "Wheel_"},
	{"id": "bmw-g80-m3", "name": "BMW M3", "tier": "expensive", "price": 210000, "top": 250, "peak": 1.40, "grip": 1.14, "steer": 0.98, "tris": 6618, "model": "res://assets/cars/low-poly-bmw-g80-m3-ea3e807ff69e40fe82c5577ee9f0a2f4.glb", "scale": 0.9167, "axis": "z", "wheel": ""},
	{"id": "hyper-turbo-90", "name": "Hyper Turbo", "tier": "expensive", "price": 260000, "top": 288, "peak": 1.50, "grip": 1.14, "steer": 0.94, "tris": 2710, "model": "res://assets/cars/hyper-turbo-90-retro-style-model-5f2ecf9df12d42758a20ddffc469fbf8.glb", "scale": 1.0000, "axis": "x", "wheel": "Wheel_"},
	{"id": "stg-v12-96", "name": "STG V12", "tier": "expensive", "price": 320000, "top": 305, "peak": 1.55, "grip": 1.12, "steer": 0.92, "tris": 3419, "model": "res://assets/cars/stg-v12-96-retro-styled-model-85ecc07273b9467383b51067a51e53df.glb", "scale": 0.8800, "axis": "x", "wheel": "Rim_"},
]

static func by_tier(t: String) -> Array:
	var out: Array = []
	for c in CARS:
		if c["tier"] == t:
			out.append(c)
	return out

static func get_car(id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == id:
			return c
	return {}
