--!strict
-- УСІ НАЛАШТУВАННЯ ГРИ ТУТ. Міняй числа — і гра зміниться.
local Config = {
	Title = "ПАЛАТА 13",

	-- Лобі / команда
	MaxParty = 6, -- скільки людей в одній команді (1–6)
	PadCount = 4, -- скільки воріт у лобі
	PadCountdown = 20, -- секунд до старту, коли хтось став на ворота
	StartNowCountdown = 3,

	-- Єдина (необов'язкова!) покупка: золотий колір ліхтарика. На геймплей не впливає.
	-- Створи Game Pass на сайті Roblox і встав сюди його ID. 0 = кнопки в грі немає взагалі.
	GoldLightPassId = 0,

	-- СКЛАДНІСТЬ: команда вибирає її в лобі, стоячи на майданчику
	DefaultDifficulty = 2,
	Difficulty = {
		{
			Name = "ЛЕГКО", Info = "5 життів. Вона повільна й неуважна, мапа показує її поруч",
			Lives = 5, Delay = 110, -- скільки секунд спокою на початку
			Reaction = 3, -- скільки секунд придивляється, перш ніж погнатися
			Sight = 0.65, Speed = 0.82, Rest = 1.6, -- зір, швидкість, перепочинок (множники)
			Near = 0.04, -- як часто ходить туди, де гравець
			Avoid = 0.85, -- як часто обходить кімнати поруч із гравцем
			Lose = 2, -- за скільки секунд губить слід
			Scares = 1.5, -- пауза між скрімерами (множник)
			ShowMonster = true, Goals = true,
			PullOut = false, -- чи може витягти з шафи, якщо залізти в неї на очах
		},
		{
			Name = "СТРАШНО", Info = "3 життя. Можна втекти, сховатися і перехитрити",
			Lives = 3, Delay = 75, Reaction = 1.7, Sight = 1, Speed = 1, Rest = 1,
			Near = 0.14, Avoid = 0.5, Lose = 3, Scares = 1, ShowMonster = false, Goals = true, PullOut = false,
		},
		{
			Name = "КОШМАР", Info = "2 життя. Вона швидка, а мапа не підказує",
			Lives = 2, Delay = 35, Reaction = 0.6, Sight = 1.35, Speed = 1.08, Rest = 0.6,
			Near = 0.4, Avoid = 0, Lose = 4.5, Scares = 0.75, ShowMonster = false, Goals = false, PullOut = true,
		},
	},

	-- Гравець
	WalkSpeed = 10,
	SprintSpeed = 17.5,
	CrouchSpeed = 5.5,
	StaminaDrain = 13, -- за секунду бігу (усього 100)
	StaminaRegen = 11,
	BatteryDrain = 0.55, -- за секунду світла (усього 100)
	BatteryPickup = 45,

	-- Монстр (для рівня «СТРАШНО»; інші рівні множать ці числа)
	PatrolSpeed = 7,
	InvestigateSpeed = 9.5,
	ChaseSpeed = 14,
	ChaseSpeedPerObjective = 0.35, -- з кожним виконаним завданням вона швидша
	FinalSpeed = 16,
	SightLight = 44, -- з якої відстані бачить, якщо ліхтарик увімкнено
	SightDark = 21,
	SightCrouch = 10,
	RestAfterCatch = 36, -- перепочинок для гравців після нападу
	RestAfterLost = 24, -- і після того, як від неї втекли
	CatchDistance = 4.6,

	-- Манекени (рухаються, лише коли на них ніхто не дивиться)
	MannequinCount = 2,
	MannequinSpeed = 12,

	-- Завдання
	Fuses = 3,
	Valves = 3,
	ExitOpenTime = 20,

	-- Скрімери (секунди між ними)
	ScareMin = 11,
	ScareMax = 24,
	StrongScareCooldown = 28, -- найменша пауза між сильними скрімерами за таймером
	RoomScareChance = 0.4, -- шанс, що в новій кімнаті щось чекає
	TrapScareCooldown = 14, -- пауза для скрімерів-пасток (після ключа, записки, дверей)
	ClosetPeekChance = 0.55, -- як часто вона зазирає в шафу
}

return Config
