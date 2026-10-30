--!strict
-- Types shared across modules.

-- Undoes everything a component set up.
export type Cleanup = () -> ()

-- Runs when its tag is added to an instance. See Binder.
export type Component = (instance: Instance) -> Cleanup

-- Returns true when a remote argument has the right type and is in range. See Validate.
export type Checker = (value: unknown) -> boolean

-- Token bucket: refills `perSecond` tokens per second, holds at most `burst`.
export type RateLimit = { perSecond: number, burst: number }

-- Idle = waiting for the first player, Ended = players are being sent back to the lobby. See MatchService.
export type MatchPhase = "Idle" | "Build" | "Combat" | "Ended"

export type MatchMode = "Survival"

-- What a match place runs. The lobby sends it as teleport data. `party` lists the user IDs allowed in;
-- nil lets anyone in (a test match started straight in the match place).
export type MatchSetup = { mode: MatchMode, map: string, party: { number }? }

return {}
