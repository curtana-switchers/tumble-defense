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

export type MatchResult = "Won" | "Lost"

-- Small, medium and large. See DESIGN.md, Enemies.
export type EnemyKind = "Zipper" | "Bumbler" | "Brute"

-- `speed` in studs per second, `size` = body diameter in studs.
export type EnemyStats = { maxHp: number, speed: number, coreDamage: number, size: number, color: Color3 }

-- `count` enemies of `kind`, the first `delay` seconds into the wave (default 0), then one every `interval` seconds.
export type WaveGroup = { kind: EnemyKind, count: number, interval: number, delay: number? }

-- One combat phase. Its groups spawn side by side.
export type Wave = { WaveGroup }

-- One enemy due `at` seconds after the combat phase starts. See WaveRules.
export type WaveSpawn = { at: number, kind: EnemyKind }

-- A walkable polyline. `starts[i]` = distance along the path at `points[i]`. See EnemyRules.
export type EnemyPath = { points: { Vector3 }, starts: { number }, length: number }

-- What a match place runs. The lobby sends it as teleport data. `party` lists the user IDs allowed in;
-- nil lets anyone in (a test match started straight in the match place).
export type MatchSetup = { mode: MatchMode, map: string, party: { number }? }

return {}
