extends RefCounted



















const TITLE: = {"ar": "الفصل الأول (عنوان مؤقت)", "en": "Chapter 1 (working title)"}

const INTRO: = [
	{"ar": "مشهد افتتاحي.", "en": "Opening scene."}, 
	{"ar": "النص النهائي هيتحط هنا لما القصة تتكتب.", "en": "The final text goes here once the story is written."}, 
	{"ar": "المشهد ده بيوري شكل السرد: سطر ورا سطر، وزرار تخطّي فوق.", "en": "This scene shows the narration format: line by line, with a skip button above."}, 
	{"ar": "يلا نبدأ.", "en": "Let's begin."}, 
]

const START_MONEY: = 250

const STAGES: = [
	{
		"id": "read_note", 
		"title": {"ar": "مهمة ١", "en": "Mission 1"}, 
		"desc": {"ar": "وصف المهمة هيتحط هنا مع القصة.", "en": "The mission description goes here with the story."}, 
		"objective": {"ar": "اتفاعل مع الورقة المضيئة في الشقة", "en": "Interact with the glowing note in the apartment"}, 
		"target": "note", "talk": "note", "unlock": ["apartment"], "reward": 0, 
	}, 
	{
		"id": "walk_plaza", 
		"title": {"ar": "مهمة ٢", "en": "Mission 2"}, 
		"desc": {"ar": "مهمة مشي لنقطة على الخريطة.", "en": "A walk-to-a-point mission on the map."}, 
		"objective": {"ar": "امشي لحد العلامة الصفرا في الشارع", "en": "Walk to the yellow marker in the street"}, 
		"target": "", "talk": "", "target_pos": [60.0, 0.0, -300.0], "need_car": false, 
		"unlock": [], "reward": 0, 
	}, 
	{
		"id": "garage_key", 
		"title": {"ar": "مهمة ٣", "en": "Mission 3"}, 
		"desc": {"ar": "مهمة دخول مكان مقفول بيتفتح مع التقدم.", "en": "An enter-a-locked-place mission that opens with progress."}, 
		"objective": {"ar": "ادخل الجراج واتفاعل مع الصندوق", "en": "Enter the garage and interact with the box"}, 
		"target": "box", "talk": "box", "unlock": ["garage"], "reward": 0, 
	}, 
	{
		"id": "first_drive", 
		"title": {"ar": "مهمة ٤", "en": "Mission 4"}, 
		"desc": {"ar": "مهمة سواقة لنقطة على الخريطة.", "en": "A drive-to-a-point mission on the map."}, 
		"objective": {"ar": "اركب العربية وقود لحد العلامة الصفرا", "en": "Get in the car and drive to the yellow marker"}, 
		"target": "", "talk": "", "target_pos": [30.0, 0.0, -100.0], "need_car": true, 
		"unlock": [], "reward": 0, 
	}, 
	{
		"id": "job_offer", 
		"title": {"ar": "مهمة ٥", "en": "Mission 5"}, 
		"desc": {"ar": "مهمة كلام مع شخصية.", "en": "A talk-to-a-character mission."}, 
		"objective": {"ar": "كلم حسن في المحل", "en": "Talk to Hassan in the shop"}, 
		"target": "hassan", "talk": "hassan", "unlock": ["shop"], "reward": 0, 
	}, 
	{
		"id": "deliver", 
		"title": {"ar": "مهمة ٦", "en": "Mission 6"}, 
		"desc": {"ar": "مهمة توصيل بمكافأة فلوس.", "en": "A delivery mission with a money reward."}, 
		"objective": {"ar": "كلم الجرسون في الكافيه (المكافأة ١٥٠)", "en": "Talk to the waiter in the cafe (reward 150)"}, 
		"target": "waiter", "talk": "waiter", "unlock": ["cafe"], "reward": 150, 
	}, 
	{
		"id": "repair", 
		"title": {"ar": "مهمة ٧", "en": "Mission 7"}, 
		"desc": {"ar": "مهمة ليها تكلفة: مش هتكمل غير لما يكون معاك فلوس كفاية.", "en": "A mission with a cost: it only completes when you can afford it."}, 
		"objective": {"ar": "ارجع الجراج واتفاعل مع الصندوق (التكلفة ١٠٠)", "en": "Return to the garage and use the box (costs 100)"}, 
		"target": "box", "talk": "box", "unlock": [], "reward": 0, "cost": 100, 
	}, 
	{
		"id": "end", 
		"title": {"ar": "نهاية الفصل", "en": "End of the chapter"}, 
		"desc": {"ar": "القصة الحقيقية هتيجي هنا.", "en": "The real story goes here."}, 
		"objective": {"ar": "المهام خلصت. القصة الحقيقية جاية.", "en": "The missions are over. The real story is coming."}, 
		"target": "", "talk": "", "unlock": [], "reward": 0, 
	}, 
]

const TALK: = {
	"note": {
		"speaker": {"ar": "ورقة", "en": "Note"}, 
		"by_stage": {
			"read_note": [
				{"ar": "لو بتقرا ده، يبقى الشغل بدأ.", "en": "If you are reading this, the work has started."}, 
				{"ar": "محتاج عربية، ومحتاج تتحرك بسرعة. أول مشوار في الشارع.", "en": "You need a car, and you need to move fast. First run is out on the street."}, 
			], 
		}, 
		"default": [{"ar": "الورقة لسه على الأرض. مش محتاج تقراها تاني.", "en": "The note is still on the floor. You do not need to read it again."}], 
	}, 
	"box": {
		"speaker": {"ar": "الجراج", "en": "The garage"}, 
		"by_stage": {
			"garage_key": [
				{"ar": "الجراج اتفتح. الصندوق ده بيحفظ اللي بتجيبه.", "en": "The garage is open. This box keeps what you bring in."}, 
				{"ar": "خد اللي فيه وكمّل.", "en": "Take what is inside and keep going."}, 
			], 
			"repair": [
				{"ar": "خلصنا. اتخصم منك ١٠٠.", "en": "Done. That cost you 100."}, 
				{"ar": "العربية جاهزة تاني.", "en": "The car is ready again."}, 
			], 
		}, 
		"cant_afford": [
			{"ar": "ده بيكلف ١٠٠، ومش معاك كفاية.", "en": "This costs 100 and you do not have enough."}, 
			{"ar": "اشتغل شوية وارجع.", "en": "Work a bit and come back."}, 
		], 
		"default": [{"ar": "مفيش جديد هنا دلوقتي.", "en": "Nothing new here right now."}], 
	}, 
	"hassan": {
		"speaker": {"ar": "حسن", "en": "Hassan"}, 
		"by_stage": {
			"job_offer": [
				{"ar": "أهلاً. أنا حسن، بصحّح العربيات في الشارع ده.", "en": "Hey. I am Hassan, I fix cars on this street."}, 
				{"ar": "لو عايز شغل، الكافيه على الناصية بيدوّر على حد يوصّل.", "en": "If you want work, the cafe on the corner is looking for a runner."}, 
			], 
		}, 
		"default": [{"ar": "لسه مفيش حاجة جديدة يا صاحبي.", "en": "Nothing new yet, my friend."}], 
	}, 
	"waiter": {
		"speaker": {"ar": "الجرسون", "en": "The waiter"}, 
		"by_stage": {
			"deliver": [
				{"ar": "وصلت؟ تمام. الطلب كان مستنيك.", "en": "You made it. The order was waiting on you."}, 
				{"ar": "خد الـ١٥٠، ولو عايز شغل تاني تعال هنا.", "en": "Here is your 150. Come back if you want more work."}, 
			], 
		}, 
		"default": [{"ar": "اتفضل. لسه مفيش طلبات جديدة.", "en": "Welcome. No new orders yet."}], 
	}, 
}
