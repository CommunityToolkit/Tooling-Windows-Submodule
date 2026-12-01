# Copilot instructions: Community Toolkit Tooling

Shared build/sample/test infrastructure of CommunityToolkit/Windows and CommunityToolkit/Labs-Windows, consumed as their `tooling/` git submodule. There is no product code here: it is the MultiTarget MSBuild system, sample/test project heads, Roslyn generators, PowerShell scripts and the `ctk-component` dotnet template.

## Layout assumption (read first)
- `ToolingDirectory`/`RepositoryDirectory` come from the *consumer's* root `Directory.Build.props`; this repo has none. Tooling CI copies `.github/workflows/config/*` and `global.json` into the parent of a `tooling/` checkout and creates a sibling `components/`. Scripts rely on this layout (`$PSScriptRoot/../components/<Name>`, `./tooling/...`).
- Consequently components, heads and the template cannot be built in place. Only `CommunityToolkit.Tooling.sln` (generators + tests) can. For everything else use the `validate-in-consumer-layout` skill.
- Consumer repos build Release with `TreatWarningsAsErrors` and `EnforceCodeStyleInBuild` (see Labs-Windows `Directory.Build.props`); the tooling CI config does neither. A tooling change that adds warnings or style violations can pass here and break consumers.

## MultiTarget in brief (details: `.github/instructions/multitarget.instructions.md`)
- A component's `<MultiTarget>` lists what it *can* target; scripts write the *enabled* set into `MultiTarget/EnabledMultiTargets.props`; `TargetFrameworks` is the result.
- `uwp` (WinUI 2) and `wasdk` (WinUI 3) share the same TFMs, so they can never be *enabled* together. `-WinUIMajorVersion`/`-winui` picks: 2 keeps `uwp` (+ `netstandard`), 3 keeps everything except `uwp` (`wasdk` + Uno: `wasm`, `wpf`, `linuxgtk`, `macos`, `ios`, `android`). Uno means WinUI 3 (`Uno.WinUI`) only.
- With default arguments the scripts resolve to WinUI 3 and silently drop `uwp`. Ask for UWP explicitly (`-MultiTargets uwp` or `-winui 2`).

## Never
- Commit changes to `MultiTarget/EnabledMultiTargets.props`: every `Generate*`/`Build-*` script rewrites it. Run `git checkout -- MultiTarget/EnabledMultiTargets.props` before committing.
- Add or hand-edit generated, git-ignored output: `*.slnx`/`*.sln` (except `CommunityToolkit.Tooling.sln`), `heads/`, `MultiTarget/Generated/`. They are deleted and regenerated on each script run. If a script fails, fix the script or template instead of hand-writing solutions, heads or project references.
- Re-introduce removed support: legacy UWP (`uap10.0`), MSBuild.Sdk.Extras, SlnGen, Uno on WinUI 2 (the `Uno.UI` package, `UseUnoWinUI.ps1`). The `Uno.UI.Adapter.*` logging package in the wasm head is unrelated and fine.
- Hard-code `TargetFrameworks` or Uno TFMs in a component project to work around the MultiTarget system.
- Add CI matrix dimensions other than `multitarget` and `winui` in `.github/workflows/build.yml`; a knob that only varies a build parameter belongs in a workflow variable, not a matrix axis.

## Commands
- Generators and their tests: `dotnet build CommunityToolkit.Tooling.sln -p:Configuration=Release`, then `dotnet test CommunityToolkit.Tooling.sln -p:Configuration=Release --no-build` (test projects target net8.0, so the .NET 8 runtime is required; SDK pinned in `global.json`).
- XAML style (enforced by CI): `./ApplyXamlStyling.ps1 -Main` (CI runs `-Passive` under Windows PowerShell 5.1).

## Code conventions that bite
- Conditional compilation: `WINUI3` is defined for every WinUI 3 target (wasdk *and* Uno) and `WINUI2` for WinUI 2 UWP. `WINAPPSDK` is also defined for Uno (legacy alias), so prefer `WINUI3`; `!WINUI3` does not mean "UWP only". Use `WINDOWS_UWP` for platform checks.
- MSBuild conditions on `WinUIMajorVersion` must be positive matches (`== '3'`), never `!= '2'`: netstandard projects leave it unset.
- New C# files need the .NET Foundation license header enforced by `.editorconfig` (CRLF, 4 spaces).
