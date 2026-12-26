local myname, ns = ...

-- Adapt Retail's native percentage-based scrollbar to integer mail offsets.
function ns.tekScrollBar(parent, offset)
	local f = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	f:SetPoint("TOPRIGHT", -(offset or 0), -2)
	f:SetPoint("BOTTOMRIGHT", -(offset or 0), 2)

	local itemCount, maxOffset, lastOffset = nil, 0, 0
	local step, visibleRows = 1, 1
	local updatingRange = false

	function f:GetValue()
		return math.floor(self:GetScrollPercentage() * maxOffset + 0.5)
	end

	function f:SetValue(value)
		value = math.max(0, math.min(maxOffset, math.floor(value + 0.5)))
		self:SetScrollPercentage(maxOffset > 0 and value / maxOffset or 0, true)
	end

	function f:SetItemCount(count)
		if itemCount ~= count then self:UpdateRange(count) end
	end

	-- The number of rows in view, and how many the arrows move.
	function f:SetRows(newVisibleRows, newStep)
		if visibleRows == newVisibleRows and step == newStep then return end
		visibleRows, step = newVisibleRows, newStep
		if itemCount then self:UpdateRange(itemCount) end
	end

	function f:UpdateRange(count)
		local previousOffset = self:GetValue()
		itemCount = count
		maxOffset = math.max(0, count - visibleRows)

		-- Range changes preserve the mail offset, not the scroll percentage.
		-- The caller will refresh rows after recalculating the range.
		updatingRange = true
		self:SetPanExtentPercentage(maxOffset > 0 and math.min(1, step / maxOffset) or 0)
		self:SetVisibleExtentPercentage(count > 0 and math.min(1, visibleRows / count) or 1)
		self:SetValue(previousOffset)
		lastOffset = self:GetValue()
		updatingRange = false
	end

	f:RegisterCallback(ScrollBarMixin.Event.OnScroll, function()
		local value = f:GetValue()
		if not updatingRange and value ~= lastOffset then
			lastOffset = value
			if f.OnValueChanged then f.OnValueChanged(f, value) end
		end
	end, f)

	return f
end
