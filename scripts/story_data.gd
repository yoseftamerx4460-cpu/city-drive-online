extends RefCounted



















const TITLE: = {"ar": "الفصل الأول (عنوان مؤقت)", "en": "Chapter 1 (working title)"}

const INTRO: = [
	{"ar": "مشهد افتتاحي تجريبي.", "en": "Placeholder opening scene."}, 
	{"ar": "النص النهائي هيتحط هنا لما القصة تتكتب.", "en": "The final text goes here once the story is written."}, 
	{"ar": "المشهد ده بيوري شكل السرد: سطر ورا سطر، وزرار تخطّي فوق.", "en": "This scene shows the narration format: line by line, with a skip button above."}, 
	{"ar": "يلا نبدأ.", "en": "Let's begin."}, 
]

const START_MONEY: = 250

const STAGES: = [
	{
		"id": "read_note", 
		"title": {"ar": "مهمة تجريبية ١", "en": "Placeholder mission 1"}, 
		"desc": {"ar": "وصف المهمة هيتحط هنا مع القصة.", "en": "The mission description goes here with the story."}, 
		"objective": {"ar": "(تجريبي) اتفاعل مع الورقة المضيئة في الشقة", "en": "(Placeholder) Interact with the glowing note in the apartment"}, 
		"target": "note", "talk": "note", "unlock": ["apartment"], "reward": 0, 
	}, 
	{
		"id": "walk_plaza", 
		"title": {"ar": "مهمة تجريبية ٢", "en": "Placeholder mission 2"}, 
		"desc": {"ar": "مهمة مشي لنقطة على الخريطة.", "en": "A walk-to-a-point mission on the map."}, 
		"objective": {"ar": "(تجريبي) امشي لحد العلامة الصفرا في الشارع", "en": "(Placeholder) Walk to the yellow marker in the street"}, 
		"target": "", "talk": "", "target_pos": [60.0, 0.0, -300.0], "need_car": false, 
		"unlock": [], "reward": 0, 
	}, 
	{
		"id": "garage_key", 
		"title": {"ar": "مهمة تجريبية ٣", "en": "Placeholder mission 3"}, 
		"desc": {"ar": "مهمة دخول مكان مقفول بيتفتح مع التقدم.", "en": "An enter-a-locked-place mission that opens with progress."}, 
		"objective": {"ar": "(تجريبي) ادخل الجراج واتفاعل مع الصندوق", "en": "(Placeholder) Enter the garage and interact with the box"}, 
		"target": "box", "talk": "box", "unlock": ["garage"], "reward": 0, 
	}, 
	{
		"id": "first_drive", 
		"title": {"ar": "مهمة تجريبية ٤", "en": "Placeholder mission 4"}, 
		"desc": {"ar": "مهمة سواقة لنقطة على الخريطة.", "en": "A drive-to-a-point mission on the map."}, 
		"objective": {"ar": "(تجريبي) اركب العربية وقود لحد العلامة الصفرا", "en": "(Placeholder) Get in the car and drive to the yellow marker"}, 
		"target": "", "talk": "", "target_pos": [30.0, 0.0, -100.0], "need_car": true, 
		"unlock": [], "reward": 0, 
	}, 
	{
		"id": "job_offer", 
		"title": {"ar": "مهمة تجريبية ٥", "en": "Placeholder mission 5"}, 
		"desc": {"ar": "مهمة كلام مع شخصية.", "en": "A talk-to-a-character mission."}, 
		"objective": {"ar": "(تجريبي) كلم حسن في المحل", "en": "(Placeholder) Talk to Hassan in the shop"}, 
		"target": "hassan", "talk": "hassan", "unlock": ["shop"], "reward": 0, 
	}, 
	{
		"id": "deliver", 
		"title": {"ar": "مهمة تجريبية ٦", "en": "Placeholder mission 6"}, 
		"desc": {"ar": "مهمة توصيل بمكافأة فلوس.", "en": "A delivery mission with a money reward."}, 
		"objective": {"ar": "(تجريبي) كلم الجرسون في الكافيه (المكافأة ١٥٠)", "en": "(Placeholder) Talk to the waiter in the cafe (reward 150)"}, 
		"target": "waiter", "talk": "waiter", "unlock": ["cafe"], "reward": 150, 
	}, 
	{
		"id": "repair", 
		"title": {"ar": "مهمة تجريبية ٧", "en": "Placeholder mission 7"}, 
		"desc": {"ar": "مهمة ليها تكلفة: مش هتكمل غير لما يكون معاك فلوس كفاية.", "en": "A mission with a cost: it only completes when you can afford it."}, 
		"objective": {"ar": "(تجريبي) ارجع الجراج واتفاعل مع الصندوق (التكلفة ١٠٠)", "en": "(Placeholder) Return to the garage and use the box (costs 100)"}, 
		"target": "box", "talk": "box", "unlock": [], "reward": 0, "cost": 100, 
	}, 
	{
		"id": "end", 
		"title": {"ar": "نهاية المحتوى التجريبي", "en": "End of the placeholder content"}, 
		"desc": {"ar": "القصة الحقيقية هتيجي هنا.", "en": "The real story goes here."}, 
		"objective": {"ar": "المهام التجريبية خلصت. القصة الحقيقية جاية.", "en": "The placeholder missions are over. The real story is coming."}, 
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
