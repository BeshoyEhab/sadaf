# Upstream Sync `d88fc0a1 → be1da29a` (2026-12-28)

**Goal:** port the upstream fixes that matter on Hyprland 0.57 and have no
dependency on upstream's new C++ modules. Upstream landed a large refactor on
2026-12-21 (C++ scheme, notification models, `caelestia-lib`); that needs its
own plan and is **not** part of this one.

**Status:** the ports below are done. Refreshing the vendored `shell/upstream`
base is **still open**: it stays at `d88fc0a1` until the refactor is planned.

| Commit | Subject | Disposition |
|---|---|---|
| `40bb89f2` | update for Hyprland 0.57 | **ported**, by name instead of `address` (below) |
| `e2548b68` | caps/num lock binds shadowed | **ported** (`services/Hypr.qml`) |
| `466aaaf5` | wrap battery popout text | **ported** |
| `872554e6` | ignore sidebar state when disabled | **ported** |
| `179c6203`, `ef5f7656` | restore lock on init | defer: the fork's lock has its own pre-lock dim flow |
| `e357dfb2` | `lock.enabled` disables lock | defer: C++ config change |
| `8c92a8cf`, `6dfba122`, `6243d2dd` | notification click, eliding, image notify | defer: need the C++ notification models |
| `d7da41fd`, `a16c9a39`, `2db5a09b`, `23152036` | C++ scheme module | defer: own plan |
| `db5a1e57`, `5c96659b`, `bad3e455`, `7490f463` | C++ notification models | defer: own plan |
| `de243690`, `94e2e4b4`, `5eed782b` | region picker + annotations | defer: feature |
| `df1bf2a5`, `08a82412`, `795e4350`, `019bda23`, `039ff5c8`, `36cc254b` | features | defer |
| `chore(nix)`, `ci`, `build` | | skip |

**Hyprland 0.57 and workspace identity.** Special workspaces have no numeric
`id` any more; Quickshell shows 0 or -1 for all of them. Upstream moved to the
new `address` property, which Quickshell older than 0.3.2 does not have. The
fork uses `Hypr.wsKey()` (`services/WorkspaceKeys.js`): the id for normal
workspaces and the full name for special ones. It works on both.
