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

	-- Гравець
	Lives = 3,
	WalkSpeed = 10,
	SprintSpeed = 17.5,
	CrouchSpeed = 5.5,
	StaminaDrain = 15, -- за секунду бігу (усього 100)
	StaminaRegen = 11,
	BatteryDrain = 0.55, -- за секунду світла (усього 100)
	BatteryPickup = 45,

	-- Монстр
	MonsterDelay = 40, -- скільки секунд спокою на початку
	PatrolSpeed = 7.5,
	InvestigateSpeed = 11,
	ChaseSpeed = 14.3,
	ChaseSpeedPerObjective = 0.4, -- з кожним виконаним завданням вона швидша
	FinalSpeed = 16.2,
	SightLight = 54, -- з якої відстані бачить, якщо ліхтарик увімкнено
	SightDark = 34,
	SightCrouch = 18,
	LoseSightTime = 4,
	RestAfterCatch = 30, -- перепочинок для гравців після нападу
	RestAfterLost = 14, -- і після того, як від неї втекли
	PatrolNearPlayer = 0.4, -- як часто вона «випадково» блукає поруч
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
