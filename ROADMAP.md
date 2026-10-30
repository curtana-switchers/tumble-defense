# Roadmap

## Versioning
`Status.Milestone.Step.SubStep`, stored in `src/shared/Version.luau`.
- **Status**: 0 = Alpha. Changes only when the user decides.
- **Milestone**: the milestone number below.
- **Step**: the task number within the milestone.
- **SubStep**: usually 0; bumped for fixes to a finished step.

Each finished task bumps the version and gets a commit. Each verified milestone gets a git tag `v<version>`.

## Milestone rules
- Build a vertical slice first: the thinnest playable version of the core loop, end to end.
- Every milestone ends with: 🤖 AI code review → fixes → 🎮 user playtest → tag.
- Tasks are sized for one chat each. ✅ = done.

## M0: Setup
- [x] 0.0.1.0 Toolchain, Rojo, Studio MCP, project skeleton, instruction files

## M1: Vertical slice
- [ ] 0.1.1.0 Foundations: component binder, remote setup and validation helpers, Types and Config modules
- [ ] 0.1.2.0 _(tasks to be planned from DESIGN.md)_
- [ ] 🤖 AI code review of M1
- [ ] 🎮 User playtest of M1, then tag

## M2: _(to be planned)_
- [ ] 🤖 AI code review of M2
- [ ] 🎮 User playtest of M2, then tag
