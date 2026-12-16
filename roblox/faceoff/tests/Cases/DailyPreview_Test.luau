return function(t)
	local DailyPreview = require(game:GetService("ReplicatedStorage").Shared.DailyPreview)

	t.test("pending chest points to the lobby before promising tomorrow's prize", function()
		t.expect.equal(DailyPreview.Line(false, 150), "🎁 Claim today's chest in the lobby. Tomorrow: +150!")
	end)

	t.test("claimed chest shows the supplied next reward", function()
		t.expect.equal(DailyPreview.Line(true, 300), "🎁 Come back tomorrow for +300!")
	end)
end
