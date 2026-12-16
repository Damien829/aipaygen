return function(t)
	local DailyPreview = require(game:GetService("ReplicatedStorage").Shared.DailyPreview)

	t.test("pending chest shows its status and tomorrow's reward without a claim instruction", function()
		t.expect.equal(DailyPreview.Line(false, 150), "🎁 Daily chest waiting. Tomorrow: +150!")
	end)

	t.test("claimed chest keeps the return reminder and tomorrow's reward", function()
		t.expect.equal(DailyPreview.Line(true, 300), "🎁 Come back tomorrow for +300!")
	end)
end
