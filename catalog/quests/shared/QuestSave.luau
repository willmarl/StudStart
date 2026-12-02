--[[
	Quests' save fragment (Shared/Core/Save adds it to every save): d.Quests = { Day, Week,
	Daily, Weekly, Bonus, Days } (shared/QuestMath's header). Additive: an old save gets an empty
	record and the next refresh deals its sets. No version bump.
]]

local QuestMath = require(script.Parent.QuestMath)

local QuestSave = {}

QuestSave.field = QuestMath.Key
QuestSave.default = QuestMath.empty()

function QuestSave.sanitize(v: any, _d: any): any
	return QuestMath.clean(v)
end

return QuestSave
