--[[
	Analytics (Roblox AnalyticsService), one thin wrapper so every call site is one line and
	Studio prints what would be logged. Never throws (analytics must not break gameplay).

	  Analytics.custom(player, name, value?, fields?)        a custom event; fields = up to 3 strings
	  Analytics.source(player, amount, balance, sku, txType?) currency IN (txType "Gameplay" | "IAP" | "TimedReward" | "Onboarding" | "Shop")
	  Analytics.sink(player, amount, balance, sku, txType?)   currency OUT
	  Analytics.funnel(player, step, name)                    the onboarding funnel (step 1 = joined)
	Web analogy: a typed wrapper over a metrics SDK.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)

local Analytics = {}

local STUDIO = RunService:IsStudio()

local function log(...)
	if STUDIO then
		print("[Analytics]", ...)
	end
end

local function fieldsOf(list: { string }?): any
	if not list or #list == 0 then
		return nil
	end
	local f = {}
	local keys = { Enum.AnalyticsCustomFieldKeys.CustomField01, Enum.AnalyticsCustomFieldKeys.CustomField02, Enum.AnalyticsCustomFieldKeys.CustomField03 }
	for i = 1, math.min(3, #list) do
		f[keys[i].Name] = list[i]
	end
	return f
end

function Analytics.custom(player: Player, name: string, value: number?, fields: { string }?)
	log("custom", name, value or 1, if fields then table.concat(fields, " | ") else "")
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fieldsOf(fields))
	end)
end

local function econ(flow, player: Player, amount: number, balance: number, sku: string, txType: string?)
	if amount <= 0 then
		return
	end
	log(if flow == Enum.AnalyticsEconomyFlowType.Source then "source" else "sink", sku, amount, balance, txType or "Gameplay")
	pcall(function()
		local tx = (Enum.AnalyticsEconomyTransactionType :: any)[txType or "Gameplay"] or Enum.AnalyticsEconomyTransactionType.Gameplay
		AnalyticsService:LogEconomyEvent(player, flow, Game.currency.key, amount, balance, tx.Name, sku)
	end)
end

function Analytics.source(player: Player, amount: number, balance: number, sku: string, txType: string?)
	econ(Enum.AnalyticsEconomyFlowType.Source, player, amount, balance, sku, txType)
end

function Analytics.sink(player: Player, amount: number, balance: number, sku: string, txType: string?)
	econ(Enum.AnalyticsEconomyFlowType.Sink, player, amount, balance, sku, txType)
end

function Analytics.funnel(player: Player, step: number, name: string)
	log("funnel", step, name)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

return Analytics
