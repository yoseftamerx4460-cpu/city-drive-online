extends Node

signal changed

var lang: = "ar"

var strings: = {
	"speed_unit": {"ar": "كم/س", "en": "km/h"}, 
	"hint": {"ar": "اسحب على الشمال للتوجيه، وعلى اليمين للبنزين والفرامل", "en": "Drag on the left to steer, right side for gas and brake"}, 
	"hint_foot": {"ar": "حرّك الشخصية بالعصا، واقترب من السيارة واضغط دخول", "en": "Move with the stick, then walk up to the car and press enter"}, 
	"hint_room": {"ar": "حرّك الشخصية بالعصا واتبع الهدف", "en": "Move with the stick and follow the objective"},
	"lang": {"ar": "EN", "en": "ع"}, 
	"quality": {"ar": "جودة", "en": "Quality"}, 
	"look": {"ar": "شكل", "en": "Look"}, 
	"look_title": {"ar": "شكل شخصيتك", "en": "Your look"}, 
	"look_done": {"ar": "تم", "en": "Done"}, 
	"look_skin": {"ar": "البشرة", "en": "Skin"}, 
	"look_jacket": {"ar": "الجاكيت", "en": "Jacket"}, 
	"look_jeans": {"ar": "البنطلون", "en": "Pants"}, 
	"look_shoe": {"ar": "الجزمة", "en": "Shoes"}, 
	"look_hair": {"ar": "الشعر", "en": "Hair"}, 
	"quality_high": {"ar": "جودة عالية", "en": "High quality"}, 
	"quality_low": {"ar": "جودة منخفضة (أداء أسرع)", "en": "Low quality (faster)"}, 
	"building": {"ar": "جارٍ بناء المدينة…", "en": "Building the city..."}, 
	"btn_gas": {"ar": "بنزين", "en": "GAS"}, 
	"btn_brake": {"ar": "فرامل", "en": "BRAKE"}, 
	"btn_hand": {"ar": "يد", "en": "HAND"}, 
	"btn_run": {"ar": "جري", "en": "RUN"}, 
	"btn_jump": {"ar": "قفز", "en": "JUMP"}, 
	"btn_enter": {"ar": "دخول", "en": "ENTER"}, 
	"btn_exit": {"ar": "خروج", "en": "EXIT"}, 
	"mode_foot": {"ar": "على القدمين", "en": "On foot"}, 
	"mode_drive": {"ar": "في السيارة", "en": "Driving"}, 
	"prompt_enter": {"ar": "اضغط دخول عشان تركب العربية", "en": "Press enter to get in"}, 
	"place_apartment": {"ar": "الشقة", "en": "Apartment"}, 
	"place_garage": {"ar": "الجراج", "en": "Garage"}, 
	"place_shop": {"ar": "المحل", "en": "Shop"}, 
	"place_cafe": {"ar": "الكافيه", "en": "Cafe"}, 
	"place_vipers": {"ar": "وكر الأفاعي", "en": "Vipers"}, 
	"place_marchetti": {"ar": "مطعم ماركيتي", "en": "Marchetti"}, 
	"place_scrap": {"ar": "ملوك الخردة", "en": "Scrap Kings"}, 
	"prompt_door": {"ar": "اضغط دخول عشان تدخل", "en": "Press enter to go in"}, 
	"prompt_leave": {"ar": "اضغط دخول عشان تخرج", "en": "Press enter to leave"}, 
	"prompt_locked": {"ar": "مقفول لسه", "en": "Locked for now"}, 
	"prompt_talk": {"ar": "اضغط دخول عشان تتفاعل", "en": "Press enter to interact"}, 
	"dialog_next": {"ar": "المس للمتابعة", "en": "Tap to continue"}, 
	"skip": {"ar": "تخطي", "en": "Skip"}, 
	"stage": {"ar": "المرحلة 0.5 — الفصل الأول", "en": "Stage 0.5 - chapter 1"}, 
	"money": {"ar": "الفلوس: %d ج", "en": "Cash: %d"}, 
	"save": {"ar": "حفظ", "en": "Save"}, 
	"language": {"ar": "اللغة", "en": "Language"}, 
	"fps_counter": {"ar": "عداد الإطارات", "en": "FPS counter"}, 
	"on": {"ar": "مفتوح", "en": "On"}, 
	"off": {"ar": "مقفول", "en": "Off"}, 
	"close": {"ar": "إغلاق", "en": "Close"}, 
	"boot_world": {"ar": "بنجهّز العالم", "en": "Setting up the world"}, 
	"boot_city": {"ar": "بنبني المدينة", "en": "Building the city"}, 
	"boot_places": {"ar": "بنحط الأماكن", "en": "Placing the places"}, 
	"boot_properties": {"ar": "بنحط المباني", "en": "Placing the buildings"}, 
	"boot_cars": {"ar": "بنحط العربيات والناس", "en": "Placing cars and people"}, 
	"boot_map": {"ar": "بنرسم الخريطة", "en": "Drawing the map"}, 
	"boot_rooms": {"ar": "بنجهّز الأوض", "en": "Setting up the rooms"}, 
	"boot_ready": {"ar": "جاهز", "en": "Ready"}, 
	"saved": {"ar": "اتحفظت اللعبة", "en": "Game saved"}, 
	"new_mission": {"ar": "مهمة جديدة", "en": "New mission"}, 
	"reward": {"ar": "المكافأة: %d ج", "en": "Reward: %d"}, 
	"cost": {"ar": "التكلفة: %d ج", "en": "Cost: %d"}, 
	"prop_buy": {"ar": "اضغط دخول لشراء %s (%d ج)", "en": "Press enter to buy %s (%d)"}, 
	"prop_broke": {"ar": "%s للبيع (%d ج) - فلوسك مش كفاية", "en": "%s for sale (%d) - you cannot afford it"}, 
	"prop_collect": {"ar": "اضغط دخول لتحصيل %d ج من %s", "en": "Press enter to collect %d from %s"}, 
	"prop_bought": {"ar": "تم الشراء! %s بقت ملكك", "en": "Bought! %s is yours now"}, 
	"prop_collected": {"ar": "اتحصلت %d ج من %s", "en": "Collected %d from %s"}, 
	"gun_owned": {"ar": "%s معاك خلاص - اضغط دخول تشيله", "en": "%s is already yours - press enter to take it"}, 
	"gun_take": {"ar": "شلت %s", "en": "Took %s"}, 
	"prop_not_enough": {"ar": "فلوسك مش كفاية لشراء %s", "en": "Not enough money to buy %s"}, 
	"prop_empty": {"ar": "%s شغال - لسه مفيش أرباح للتحصيل", "en": "%s is running - no profit to collect yet"}, 
	"prop_for_sale": {"ar": "للبيع", "en": "For sale"}, 
	"prop_owned": {"ar": "مملوك", "en": "Owned"}, 
	"dist_park": {"ar": "الحديقة الكبيرة", "en": "Grand Park"}, 
	"dist_down": {"ar": "وسط المدينة", "en": "Downtown"}, 
	"dist_old": {"ar": "الحي القديم", "en": "Old Town"}, 
	"dist_res": {"ar": "حي سكني", "en": "Residential"}, 
	"dist_com": {"ar": "المنطقة التجارية", "en": "Commercial"}, 
	"dist_river": {"ar": "الكورنيش", "en": "Corniche"}, 
	"stat_stamina": {"ar": "تحمّل", "en": "Stamina"}, 
	"stat_strength": {"ar": "قوة", "en": "Strength"}, 
	"stat_driving": {"ar": "سواقة", "en": "Driving"}, 
	"stat_stealth": {"ar": "تخفّي", "en": "Stealth"}, 
}

func t(key: String) -> String:
	var row = strings.get(key, null)
	if row == null:
		return key
	return row.get(lang, key)

func rtl() -> bool:
	return lang == "ar"

func toggle() -> void :
	lang = "en" if lang == "ar" else "ar"
	changed.emit()
