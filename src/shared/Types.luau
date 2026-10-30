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

-- Idle = no match running. See MatchService.
export type MatchPhase = "Idle" | "Build" | "Combat"

return {}
