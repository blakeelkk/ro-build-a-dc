--!strict
-- Analytics (v0.4): the one place that calls AnalyticsService, so currency names, transaction
-- types and funnel steps stay consistent. Events only send from a published place's server;
-- in Studio they do nothing. A failed call never breaks gameplay.
--
-- Plan (design doc, v0.4): one currency, "Cash".
--   Sources: server income (batched once a minute), offline earnings, wood sales, item sales.
--   Sinks: shop purchases, with the item id as the SKU.
--   Onboarding funnel: 1 "Player Joined", then each tutorial step in TutorialService.STEPS order.

local AnalyticsService = game:GetService("AnalyticsService")

local Log = require(script.Parent.Log)

local Analytics = {}

local CURRENCY = "Cash"

local function call(method: string, ...: any)
	local ok, err = pcall((AnalyticsService :: any)[method], AnalyticsService, ...)
	if not ok then
		Log.warn("Analytics", "event failed", { method = method, err = err })
	end
end

-- balance is the player's cash after the change; amount is always positive.
function Analytics.source(player: Player, amount: number, balance: number, transaction: Enum.AnalyticsEconomyTransactionType, sku: string)
	if amount > 0 then
		call("LogEconomyEvent", player, Enum.AnalyticsEconomyFlowType.Source, CURRENCY, amount, balance, transaction.Name, sku)
	end
end

function Analytics.sink(player: Player, amount: number, balance: number, sku: string)
	if amount > 0 then
		call("LogEconomyEvent", player, Enum.AnalyticsEconomyFlowType.Sink, CURRENCY, amount, balance, Enum.AnalyticsEconomyTransactionType.Shop.Name, sku)
	end
end

-- Repeats are ignored by Roblox, so this is safe to call on every join and every step.
function Analytics.onboarding(player: Player, step: number, name: string)
	call("LogOnboardingFunnelStepEvent", player, step, name)
end

return Analytics
