--!nocheck
-- Прогін Lang.t на справжніх складених текстах гри
local Mock = require("./mock")
Mock.setup()
local RS = Mock.service("ReplicatedStorage")
local ctx = Mock.context(false)
local Lang = ctx.require(RS.Shared.Lang)
for _, code in { "en", "de", "ja", "ar", "hr", "km" } do
	Lang.set(code)
	print("==", code)
	for _, s in {
		"РОЗДІЛ 2/5 · Газ", "Перекрий газ: 1/3 · Тиск спадає: 12 с", "Запобіжники в генератор: 2/4 (+2)", "Bob знаходить: Червоний ключ",
		"Замкнено. Потрібно: електрика · перекритий газ", "F — ліхтарик   SHIFT — біг", "• Біг чутно, а світло видно здалеку", "[F] Увімкни ліхтарик",
		"ПІДКАЗКА: Запобіжник → Палата 7", "Вижили: 2/4\nЧас: 12:01", "ВІРА:  «Тринадцятий... Це ти?»", "Вентиль 2 можна крутити: Кухня", "Палата 13", "Касети: 1/3   [M]", "Марко",
	} do
		print("  " .. string.gsub(Lang.t(s), "\n", " | "))
	end
end
