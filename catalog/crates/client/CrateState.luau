--[[
	A tiny shared flag between the crate window and the pad watcher: is the crate window the open
	window right now (client/CrateWindow sets it while mounted)? Stepping off a pad closes the
	window only then, never another window the player opened meanwhile.
]]

return {
	open = false,
	tier = nil :: string?,
}
