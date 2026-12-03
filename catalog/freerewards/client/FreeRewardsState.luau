--[[
	A tiny shared flag between the Free Rewards window and the plate watcher (crates' CrateState):
	whether the window is mounted right now (client/FreeRewardsWindow sets it). Stepping off the
	station's plate closes the window only if it is still this one, never another window the
	player opened meanwhile.
]]

return {
	open = false,
}
