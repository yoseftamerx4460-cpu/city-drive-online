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
		"speaker": {"ar": "ورقة (نص تجريبي)", "en": "Note (placeholder)"}, 
		"by_stage": {
			"read_note": [
				{"ar": "ده سطر حوار تجريبي.", "en": "This is a placeholder dialogue line."}, 
				{"ar": "كل نصوص القصة هتتبدل بالنص الحقيقي لما القصة تتكتب.", "en": "Every story line will be replaced with the real text once the story is written."}, 
			], 
		}, 
		"default": [{"ar": "قرأت الورقة التجريبية خلاص.", "en": "You already read the placeholder note."}], 
	}, 
	"box": {
		"speaker": {"ar": "الجراج", "en": "The garage"}, 
		"by_stage": {
			"garage_key": [
				{"ar": "سطر تجريبي: وصلت المكان المطلوب.", "en": "Placeholder line: you reached the required place."}, 
				{"ar": "هنا ممكن يحصل أي حدث لما القصة تجهز.", "en": "Any event can happen here once the story is ready."}, 
			], 
			"repair": [
				{"ar": "سطر تجريبي: المهمة اللي ليها تكلفة اتنفذت.", "en": "Placeholder line: the mission with a cost is done."}, 
				{"ar": "اتخصمت التكلفة فعلًا من الفلوس.", "en": "The cost was really charged from your money."}, 
			], 
		}, 
		"cant_afford": [
			{"ar": "المهمة دي ليها تكلفة ومش معاك فلوس كفاية دلوقتي.", "en": "This mission has a cost and you do not have enough money right now."}, 
			{"ar": "اشتغل وارجع. ده مسار «مش ينفع تكمل لسه» الحقيقي.", "en": "Work, earn, and come back. This is the real 'cannot finish yet' path."}, 
		], 
		"default": [{"ar": "مفيش حاجة جديدة هنا دلوقتي.", "en": "Nothing new here right now."}], 
	}, 
	"hassan": {
		"speaker": {"ar": "حسن", "en": "Hassan"}, 
		"by_stage": {
			"job_offer": [
				{"ar": "أهلًا. أنا شخصية تجريبية.", "en": "Hello. I am a placeholder character."}, 
				{"ar": "حوارنا الحقيقي هيتكتب مع القصة.", "en": "Our real dialogue will be written with the story."}, 
			], 
		}, 
		"default": [{"ar": "حسن: لسه مفيش حوار جديد.", "en": "Hassan: no new dialogue yet."}], 
	}, 
	"waiter": {
		"speaker": {"ar": "الجرسون", "en": "The waiter"}, 
		"by_stage": {
			"deliver": [
				{"ar": "سطر تجريبي أول من الجرسون.", "en": "First placeholder line from the waiter."}, 
				{"ar": "المكافأة وصلت فعلًا. بص على عدّاد الفلوس.", "en": "The reward really arrived. Check the money counter."}, 
			], 
		}, 
		"default": [{"ar": "اتفضل. لسه مفيش حوار جديد.", "en": "Welcome. No new dialogue yet."}], 
	}, 
}
