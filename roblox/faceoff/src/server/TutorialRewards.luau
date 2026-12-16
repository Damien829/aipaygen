-- Quick Build can advance the Move installment. Both paths claim the same saved flag.
-- 150 starting coins + 3 x 50 + 100 at completion = 400 for Chrome.
local Rewards = { StepCoins = 50, Completion = 100 }

function Rewards.payStep(data, step)
	if not data or data.TutorialDone then return nil end
	if step == "QuickBuild" or step == "Move" then
		if data.TutorialFirstPaid then return nil end
		data.TutorialFirstPaid = true
	end
	data.Coins = data.Coins + Rewards.StepCoins
	return Rewards.StepCoins
end

return Rewards
