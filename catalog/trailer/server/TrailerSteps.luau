--[[
	The game's own setup steps for the trailer director (shared/TrailerShots `customSteps`).
	A step is `{ "<kind>", ... }` in a shot's setup or in TrailerShots.PRELUDE; the director calls
	TrailerSteps[kind](api, player, step) under the red slate, in order. Keep each one SILENT and
	the same on every take: write the save (api.ctx.Data.Update), set attributes, move things;
	never grant through a path that fires a toast, a level-up or a reward popup.

	api = {
	  ctx       the feature's server ctx (Data, Dev, Notify, Counters, ...: docs/CONTRACT.md)
	  run       the running shot: { id, shot, spawned = { ids a Dev lever returned }, fails }
	  dev(action, value?, quiet?) -> result   a Dev lever (its Id / Ids are kept in run.spawned)
	  warn(text)                              a setup warning (the shot still films; the smoke
	                                          and SD-style "S03 ok (1 setup warnings)" show it)
	}

	Example (a level the save IS, up or down, with no LEVEL UP! on any take):
	  level = function(api, player, st)
	      api.ctx.Data.Update(player, function(d)
	          d.Level, d.Xp = st[2], 0
	      end)
	      player:SetAttribute("Level", st[2])
	  end,
	and in TrailerShots: customSteps = { level = true }, a shot's setup { "level", 12 }.
]]

local TrailerSteps = {}

return TrailerSteps
