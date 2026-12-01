---
name: validate-in-consumer-layout
description: Build, run and test changes to MultiTarget props, ProjectHeads, ProjectTemplate, ToolkitComponent.*.props, CommunityToolkit.App.Shared, CommunityToolkit.Tests.Shared or the Generate*/Build-* PowerShell scripts the way tooling CI does. This repo cannot build components in place; this skill sets up the CI-equivalent tooling/ + components/ layout and runs the uwp (WinUI 2), wasdk and wasm (WinUI 3) legs. Not needed for changes limited to the CommunityToolkit.Tooling.* generator projects (use dotnet test on CommunityToolkit.Tooling.sln).
---

# Validate tooling changes in a consumer-like layout

Mirrors the `new-experiment`, `project-template` and `wasm-linux` jobs of `.github/workflows/build.yml`. Windows only for the first two legs.

## Prerequisites
- Visual Studio MSBuild on `PATH` (`GenerateSingleSolution.ps1` waits for a keypress otherwise): prepend `<VS>\MSBuild\Current\Bin\amd64` or use a Developer shell. .NET SDK per `global.json`.
- `vstest.console.exe` from Visual Studio (`Common7\IDE\CommonExtensions\Microsoft\TestWindow\`); CI uses `setup-vstest`.

## 1. Build the layout (use a short root, e.g. `C:\wt`)
The root must contain a checkout named `tooling` of *your current changes* (clone, worktree or copy), plus the config the consumer repos normally provide:
```powershell
mkdir C:\wt\components
copy C:\wt\tooling\.github\workflows\config\* C:\wt\
copy C:\wt\tooling\global.json C:\wt\
```
The root `nuget.config` is a *copy*: if a feed is unreachable, edit that copy only, never `.github/workflows/config/nuget.config` or anything in `tooling/`.

## 2. Create a test component from the template
```powershell
cd C:\wt\tooling\ProjectTemplate; dotnet new --install ./
cd C:\wt\components;             dotnet new ctk-component -n CiTestExp
```
(`dotnet new install` is the non-deprecated spelling; the scripts and CI still use `--install`.)

## 3. Run each CI leg (uwp/2, wasdk/3, wasm/3)
```powershell
& C:\wt\tooling\ProjectHeads\GenerateSingleSampleHeads.ps1 -MultiTargets <uwp|wasdk|wasm> -winui <2|3> -componentPath C:\wt\components\CiTestExp -Launch $false
cd C:\wt\components\CiTestExp
msbuild.exe CiTestExp.slnx /restore /nowarn:MSB4011 -p:Configuration=Release /m
```
Re-running the script regenerates `heads/` and the `.slnx`, so legs can reuse the same component. The script reports failures with `Write-Error`/`Exit` (exit code 0): confirm `heads/` and the `.slnx` were produced before building.

Tests for the uwp and wasdk legs, as in CI (from `C:\wt`; use `.Tests.wasdk.build.appxrecipe` for wasdk):
```powershell
vstest.console.exe .\components\CiTestExp\**\CiTestExp.Tests.uwp.build.appxrecipe /Framework:FrameworkUap10
```
If the WinAppSdk test host will not launch, check that the .NET runtime matching the test head's TFM is installed. The wasm leg has no tests.

## 4. Other CI checks
- Library-only wasm build (`wasm-linux` job), from `C:\wt`: `./tooling/GenerateAllSolution.ps1 -MultiTargets wasm -Launch $false`, then `./tooling/Build-Toolkit-Components.ps1 -Release -MultiTargets wasm`.
- The template itself (`project-template` job): run `GenerateSingleSampleHeads.ps1 -componentPath C:\wt\tooling\ProjectTemplate -Launch $false`, then `msbuild.exe ProjectTemplate.slnx /restore /nowarn:MSB4011 -p:Configuration=Debug` inside `ProjectTemplate\`.
- Script-only or props-only changes: also run the matrix of `Resolve-MultiTargets.ps1` inputs you touched (e.g. `-MultiTargets wasm -WinUIMajorVersion 2` must throw).

## 5. Clean up
- In the repo you edit: `git checkout -- MultiTarget/EnabledMultiTargets.props` (the scripts rewrote it) and make sure `git status` shows no generated files.
- The `ProjectTemplate` install is global: `dotnet new uninstall C:\wt\tooling\ProjectTemplate` (the `ct-tooling-heads` install is removed by the script unless it aborted).
- Delete `C:\wt` (if `tooling` was a git worktree, `git worktree remove` it first).
