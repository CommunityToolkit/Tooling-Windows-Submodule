---
applyTo: "**/*.ps1,**/*.bat"
---
# PowerShell scripts

- **Side effects.** Entry scripts mutate state, so expect a dirty tree:
  - `UseTargetFrameworks.ps1` rewrites `MultiTarget/EnabledMultiTargets.props`.
  - `GenerateAllProjectReferences.ps1` deletes and recreates `MultiTarget/Generated/`.
  - `GenerateSingleSolution.ps1` deletes `<component>/heads`, then installs the `ct-tooling-heads` dotnet template globally and uninstalls it at the end. If it aborts midway, run `dotnet new uninstall <path>\ProjectHeads\SingleComponent`.
  - `GenerateAllSolution.ps1` writes `CommunityToolkit.AllComponents.slnx` to the consumer root, above `tooling/`.
- **Layout.** They only work from the consumer layout (see the repo-wide instructions). `GenerateAllSolution.ps1` uses `./tooling/...` relative to the *current directory*, so run it from the consumer root; most others use `$PSScriptRoot/../components`.
- **Non-interactive traps.** `GenerateSingleSolution.ps1` stops on a `ReadKey` prompt if `msbuild` is not on `PATH` (run from a Developer shell or prepend VS's `MSBuild\Current\Bin\amd64`), and `-Launch` is a `[bool]` defaulting to `$true` (opens Visual Studio): pass `-Launch $false` as CI does.
- **Shared parameter surface.** The entry scripts mirror `-MultiTargets`/`-mt`, `-ExcludeMultiTargets` and `-WinUIMajorVersion`/`-winui`, and must route through `MultiTarget/Resolve-MultiTargets.ps1` (it enforces the uwp/WinUI 2 vs wasdk+Uno/WinUI 3 split and throws on unsupported combinations such as `-MultiTargets wasm -winui 2`). A new entry script must do the same.
- **Defaults.** See the repo-wide note: no `-winui` plus the default targets drops `uwp`.
- **Failures are quiet.** Several scripts report errors with `Write-Error` + `Exit` (exit code 0), e.g. `GenerateSingleSolution.ps1`. After running one, check its output and that `heads/` and the `.slnx` exist rather than trusting the exit code.
- **Runs under both Windows PowerShell 5.1 and pwsh.** `OpenSolution.bat` invokes `powershell` (5.1); the Linux CI job runs the scripts under pwsh. Avoid PowerShell 7-only syntax and .NET APIs missing from .NET Framework (for example `Path.GetRelativePath`), build paths with `Join-Path`, and mind case-sensitive file names on Linux (the scripts capitalize head names for that reason).
- `Build-Toolkit-Components.ps1` builds the `src` projects only (`-ComponentDir samples` for samples). `Build-Toolkit-Gallery.ps1` always adds `SettingsControls` and `Converters`, which the gallery needs.
- `Install-WindowsSdk.ps1` is a CI-only step (silently installs a system-wide SDK feature); never run it on a dev machine unprompted.
