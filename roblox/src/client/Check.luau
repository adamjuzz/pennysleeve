-- Only in Studio: the "Before you publish" list. The server looks at saving and the shop (Doctor.luau); this adds what
-- only a player's computer can tell: the smooth models, the sounds and the speed.
local RunService = game:GetService("RunService")
local Check = {}

function Check.new(Hud, Meshes, gui)
	local INK, PAPER, SAND = Color3.fromHex("2c1a33"), Color3.fromHex("fff8ec"), Color3.fromHex("f3dfc4")
	local list, extra, open = {}, {}, false
	local make = Hud.make
	local tab = make("TextButton", { Name = "Checklist", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.fromOffset(190, 34), BackgroundColor3 = INK, TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 14, Text = "Before you publish", ZIndex = 50 }, gui)
	tab:SetAttribute("Raw", true) -- for the owner: always in English
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, tab)
	local page = make("ScrollingFrame", { Name = "ChecklistPage", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -52), Size = UDim2.new(0, 380, 0.8, 0), BackgroundColor3 = PAPER, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 50 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, page)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 14) }, page)
	local function draw()
		for _, c in page:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local todo, n = 0, 0
		for _, from in { extra, list } do
			for _, l in from do
				n += 1
				todo += l.ok == false and 1 or 0
				local color = l.ok == true and "2f8f4a" or l.ok == false and "d9372c" or "8a5a1c"
				local t = make("TextLabel", {
					LayoutOrder = n + (l.ok == false and 0 or l.ok == nil and 100 or 200), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = SAND, BorderSizePixel = 0,
					TextColor3 = INK, Font = Enum.Font.GothamMedium, TextSize = 13, TextWrapped = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 51,
					Text = `<font color="#{color}"><b>{l.ok == true and "OK" or l.ok == false and "To do" or "Try"}</b></font>  {l.what}` .. (l.ok ~= true and `\n{(string.gsub(l.how, ">", "&gt;"))}` or ""),
				}, nil)
				t:SetAttribute("Raw", true)
				t.Parent = page
			end
		end
		tab.Text = todo > 0 and `Before you publish: {todo} to do` or "Before you publish"
	end
	tab.Activated:Connect(function()
		open = not open
		page.Visible = open
		if open then
			draw()
		end
	end)
	local self = {}
	function self.set(l)
		list = l
		draw()
	end
	function self.add(ok, what, how)
		for i, l in extra do
			if l.how == how then
				table.remove(extra, i)
				break
			end
		end
		table.insert(extra, { ok = ok, what = what, how = how })
		draw()
	end
	function self.show(on) -- out of the way while you play
		tab.Visible = on
		page.Visible = on and open
	end
	self.add(Meshes.on == true, Meshes.on and "The smooth models are on" or "The smooth models are off, the blocky ones are shown", "Your account must be ID verified. Then Game Settings > Security > Allow Mesh / Image APIs. Check it again in the published game" .. (Meshes.why and `. Roblox says: {string.sub(tostring(Meshes.why), 1, 90)}` or ""))
	local from, n, waited = os.clock(), 0, false
	RunService.Heartbeat:Connect(function() -- the slowest three seconds so far
		n += 1
		local t = os.clock() - from
		if t >= 3 then
			local fps = math.floor(n / t + 0.5)
			if waited and (not self.low or fps < self.low) then -- the first seconds are loading
				self.low = fps
				self.add(fps >= 40, `Slowest so far: {fps} pictures a second`, "Below 40 feels slow. Close other programs and try once more, then try a phone")
			end
			from, n, waited = os.clock(), 0, true
		end
	end)
	return self
end
return Check
