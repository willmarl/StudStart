--!nocheck
--[[
	The hard rules, checked (tools/lib/Doctor): no emoji, no flat images, prices end in 9,
	generated files fresh; warnings for products still at id 0, the store still off sale
	(Config/Store.onSale), TODO(agent) markers and features still in the catalog's default look
	(theme: a feature's skin, e.g. the mini games' shared/MinigameSkin, with themed not true); the
	repo's hygiene (no conflict markers, control bytes or private addresses in tracked files) and,
	with several places, places parity.
		lune run doctor            (warnings don't fail)
		lune run doctor --launch   (before publishing: warnings fail too)
	First line: "doctor: OK" or "doctor: N problems", then each finding with its fix.
]]

local process = require("@lune/process")
local Doctor = require("./lib/Doctor")

local launch = table.find(process.args, "--launch") ~= nil
local found = Doctor.run({ launch = launch })
local fails, warns = 0, 0
for _, f in found do
	if f.level == "fail" then
		fails += 1
	else
		warns += 1
	end
end
print(if fails == 0 then `doctor: OK ({warns} warnings)` else `doctor: {fails} problems ({warns} warnings)`)
for _, f in found do
	print(`  {string.upper(f.level)}  {f.rule}  {f.where}\n        fix: {f.fix}`)
end
process.exit(if fails == 0 then 0 else 1)
