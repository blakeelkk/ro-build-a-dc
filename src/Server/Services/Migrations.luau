--!strict
-- Save upgrade steps, run in order by DataService when a save is older than Config.SaveVersion.
--
-- RULE: a step that has shipped is never edited. To fix one, add a new step.
-- Each step turns a save into version `to`: { to = 2, run = function(data) ... end }.
-- Empty until the first public save layout (v0.4) changes.

export type Step = { to: number, run: (data: any) -> () }

local steps: { Step } = {}

return steps
