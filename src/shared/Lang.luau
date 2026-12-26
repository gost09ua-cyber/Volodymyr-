--!nonstrict
-- ПЕРЕКЛАД. Гра пише всі тексти українською, а цей модуль замінює їх на мову гравця.
-- Тексти лежать у ReplicatedStorage.Languages: в усіх мовах однаковий порядок рядків, як у файлі uk.
local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lang = { current = "uk" }

-- код мови, як вона сама себе називає
Lang.list = {
	{ "uk", "Українська" }, { "en", "English" }, { "es", "Español" }, { "pt", "Português" }, { "fr", "Français" }, { "de", "Deutsch" },
	{ "it", "Italiano" }, { "pl", "Polski" }, { "ru", "Русский" }, { "tr", "Türkçe" }, { "ar", "العربية" }, { "hi", "हिन्दी" },
	{ "id", "Bahasa Indonesia" }, { "ms", "Bahasa Melayu" }, { "vi", "Tiếng Việt" }, { "th", "ภาษาไทย" }, { "ja", "日本語" }, { "ko", "한국어" },
	{ "zh-hans", "简体中文" }, { "zh-hant", "繁體中文" }, { "fil", "Filipino" }, { "nl", "Nederlands" }, { "sv", "Svenska" }, { "nb", "Norsk" },
	{ "da", "Dansk" }, { "fi", "Suomi" }, { "cs", "Čeština" }, { "sk", "Slovenčina" }, { "sl", "Slovenščina" }, { "hr", "Hrvatski" },
	{ "bs", "Bosanski" }, { "sr", "Српски" }, { "bg", "Български" }, { "ro", "Română" }, { "hu", "Magyar" }, { "el", "Ελληνικά" },
	{ "sq", "Shqip" }, { "et", "Eesti" }, { "lv", "Latviešu" }, { "lt", "Lietuvių" }, { "ka", "ქართული" }, { "kk", "Қазақша" },
	{ "bn", "বাংলা" }, { "si", "සිංහල" }, { "my", "မြန်မာ" }, { "km", "ខ្មែរ" },
}
local known = {}
for _, l in Lang.list do
	known[l[1]] = true
end

local function read(code)
	local file = ReplicatedStorage.Languages:FindFirstChild(code)
	local lines = {}
	if file then
		for line in string.gmatch(require(file) :: any, "[^\r\n]+") do
			table.insert(lines, (string.gsub(line, "\\n", "\n")))
		end
	end
	return lines
end
Lang.read = read

local SOURCE = read("uk")
local exact = {} -- український рядок -> переклад
local templates = {} -- рядки з {1}, {2}

local function toPattern(s)
	local p = string.gsub(s, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return "^" .. string.gsub(p, "{%d}", "(.-)") .. "$"
end

function Lang.set(code)
	if not known[code] then
		code = "en"
	end
	Lang.current = code
	table.clear(exact)
	table.clear(templates)
	if code == "uk" then
		return
	end
	-- немає рядка в мові гравця — беремо англійський
	local own, english = read(code), read("en")
	for i, source in SOURCE do
		local line = own[i] or english[i] or source
		if string.find(source, "{%d}") then
			table.insert(templates, { pattern = toPattern(source), out = line, size = #source })
		else
			exact[source] = line
		end
	end
	-- спершу найточніші шаблони
	table.sort(templates, function(a, b)
		return a.size > b.size
	end)
end

-- складені тексти перекладаємо частинами
local SPLIT = { "\n", "   ", " · ", " → " }
local WRAP = { "^(•%s)(.+)()$", "^(%[.-%]%s)(.+)()$", "^([%w ]+ — )(.+)()$", "^()(.+)(%s+%[M%])$" }

function Lang.t(text)
	if Lang.current == "uk" or text == "" then
		return text
	end
	local hit = exact[text]
	if hit then
		return hit
	end
	for _, sep in SPLIT do
		if string.find(text, sep, 1, true) then
			local parts = string.split(text, sep)
			for i, part in parts do
				parts[i] = Lang.t(part)
			end
			return table.concat(parts, sep)
		end
	end
	local who, what = string.match(text, "^(.-):  «(.+)»$")
	if who then
		return `{Lang.t(who)}:  «{Lang.t(what)}»`
	end
	for _, w in WRAP do
		local before, body, after = string.match(text, w)
		if before then
			local done = Lang.t(body)
			if done ~= body then
				return (if type(before) == "string" then before else "") .. done .. (if type(after) == "string" then after else "")
			end
		end
	end
	for _, tpl in templates do
		local got = { string.match(text, tpl.pattern) }
		if got[1] then
			return (string.gsub(tpl.out, "{(%d)}", function(n)
				return Lang.t(got[tonumber(n) :: number] or "")
			end))
		end
	end
	return text
end

-- код Roblox (uk-ua, pt-br, zh-cn) -> наша мова
function Lang.find(locale)
	locale = string.lower((string.gsub(locale or "", "_", "-")))
	if string.sub(locale, 1, 2) == "zh" then
		return if string.find(locale, "tw") or string.find(locale, "hk") or string.find(locale, "hant") then "zh-hant" else "zh-hans"
	end
	local code = string.match(locale, "^%a+")
	if code == "no" or code == "nn" then
		code = "nb"
	elseif code == "tl" then
		code = "fil"
	end
	return if code and known[code] then code else nil
end

-- мова гравця: спершу мова Roblox, а якщо там стандартна англійська — мова комп'ютера чи телефона
function Lang.detect()
	local roblox = Lang.find(LocalizationService.RobloxLocaleId)
	if roblox and roblox ~= "en" then
		return roblox
	end
	return Lang.find(LocalizationService.SystemLocaleId) or roblox or "en"
end

return Lang
