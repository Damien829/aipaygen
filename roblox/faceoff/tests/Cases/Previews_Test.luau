return function(t)
	local Previews = require(game:GetService("ServerScriptService").Server.Previews)
	local function makeCache(build)
		return Previews.new({ A = { Kit = true }, B = { Kit = true } }, build, function(folder)
			return folder
		end)
	end

	t.test("warming builds once per key and delivers independent copies", function()
		local builds = 0
		local prepare = makeCache(function()
			builds += 1
			return Instance.new("Model")
		end)
		local first, second = Instance.new("Folder"), Instance.new("Folder")
		prepare("A")
		prepare("A", first)
		prepare("A", first)
		prepare("A", second)
		prepare("B", first)
		t.expect.equal(builds, 2)
		t.expect.equal(#first:GetChildren(), 2)
		t.expect.truthy(first.A ~= second.A)
		t.expect.truthy(first.B)
		first:Destroy()
		second:Destroy()
	end)

	t.test("overlapping requests share one build and reach both recipients", function()
		local first, second = Instance.new("Folder"), Instance.new("Folder")
		local builds = 0
		local prepare
		prepare = makeCache(function()
			builds += 1
			if builds == 1 then
				prepare("A", second)
				prepare("A", second)
			end
			return Instance.new("Model")
		end)
		prepare("A", first)
		task.wait()
		t.expect.equal(builds, 1)
		t.expect.truthy(first.A)
		t.expect.truthy(second.A)
		t.expect.equal(#second:GetChildren(), 1)
		first:Destroy()
		second:Destroy()
	end)

	t.test("PreviewSize excludes descendants missing from the delivered clone", function()
		local template = Instance.new("Model")
		local child = Instance.new("Folder", template)
		Instance.new("Folder", child)
		Instance.new("Folder", template).Archivable = false
		local prepare = makeCache(function()
			return template
		end)
		local folder = Instance.new("Folder")
		prepare("A", folder)
		local copy = folder.A
		t.expect.equal(#template:GetDescendants(), 3)
		t.expect.equal(#copy:GetDescendants(), 2)
		t.expect.equal(copy:GetAttribute("PreviewSize"), 2)
		folder:Destroy()
		template:Destroy()
	end)
end
