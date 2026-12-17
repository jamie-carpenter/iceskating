-- The strength gym's equipment: skaters do reps on it, and heavier gear unlocks with strength and
-- gives more per rep.
export type Equipment = {
	id: string,
	name: string,
	-- strength needed to use it
	required: number,
	-- strength gained per rep
	gain: number,
}

local StrengthCatalog = {}

-- lightest first
StrengthCatalog.equipment = {
	{ id = "band", name = "Resistance Band", required = 0, gain = 1 },
	{ id = "kettlebell", name = "Kettlebell", required = 75, gain = 3 },
	{ id = "squat", name = "Squat Rack", required = 400, gain = 8 },
	{ id = "legpress", name = "Leg Press", required = 1500, gain = 20 },
} :: { Equipment }

function StrengthCatalog.getEquipment(id: string): Equipment?
	for _, equipment in StrengthCatalog.equipment do
		if equipment.id == id then
			return equipment
		end
	end
	return nil
end

-- The lightest equipment still locked at this strength, if any.
function StrengthCatalog.nextEquipment(strength: number): Equipment?
	for _, equipment in StrengthCatalog.equipment do
		if strength < equipment.required then
			return equipment
		end
	end
	return nil
end

return StrengthCatalog
