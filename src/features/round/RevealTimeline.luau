-- When things happen in the results reveal, in seconds from the start of the Results phase. The
-- server steps skaters onto the podium and clients play the drumrolls, captions and confetti from
-- the same times, so they land together.
local RevealTimeline = {}

-- 3rd and 2nd place each get a short roll whose cymbal crash lands on their reveal; 1st gets a long
-- roll building to the reveal, then the fanfare
RevealTimeline.reveal = {
	[3] = 1.55,
	[2] = 3.75,
	[1] = 8.6,
}
-- how far into each roll its reveal lands
RevealTimeline.shortRollLead = 0.95
RevealTimeline.longRollLead = 3.6
-- the winner's moment ends and the final standings (with everyone's gold) take the screen
RevealTimeline.table = 12

-- When the roll for `place` starts.
function RevealTimeline.rollAt(place: number): number
	local lead = if place == 1 then RevealTimeline.longRollLead else RevealTimeline.shortRollLead
	return RevealTimeline.reveal[place] - lead
end

return RevealTimeline
