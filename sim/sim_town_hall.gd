class_name SimTownHall
extends SimBuilding
## The Town Hall: free, but only one per game. Upgrading it raises the world's tier, which
## unlocks new things. The tier belongs to the world (SimWorld.tier), so it is not lost if
## the hall is torn down and rebuilt.
##
## Tier 2 unlocks: mines on the mineral node, and tower upgrades.

const MAX_TIER := 2

## Cost to reach a tier, paid from the storehouses.
const TIER_COSTS := {
	2: {SimBuilding.Item.WOOD: 150, SimBuilding.Item.STONE: 150},
}

## What each tier unlocks (shown in the UI).
const TIER_UNLOCKS := {
	2: ["Mines on the mineral node", "Tower upgrades"],
}
