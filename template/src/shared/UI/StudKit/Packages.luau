-- StudKit/Packages
-- Where StudKit finds React-lua. GAME-OWNED: `lune run add` copies this once and never
-- overwrites it. Point it at wherever your game keeps its Wally packages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packages = ReplicatedStorage:WaitForChild("Packages")

return {
	React = require(Packages:WaitForChild("React")) :: any,
	ReactRoblox = require(Packages:WaitForChild("ReactRoblox")) :: any,
}
