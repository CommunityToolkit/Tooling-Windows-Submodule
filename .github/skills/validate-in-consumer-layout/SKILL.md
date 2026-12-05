---
name: validate-in-consumer-layout
description: Build, run and test tooling changes that affect generated consumer solutions, component or head builds, or runtime integration the way tooling CI does; use for edits to MultiTarget props, ProjectHeads, ProjectTemplate, ToolkitComponent.*.props, CommunityToolkit.App.Shared, CommunityToolkit.Tests.Shared, GlobalUsings*.cs, .github/workflows/config or the Generate*/Build-* PowerShell scripts, and for SampleGen/TestGen changes that alter what apps or generated samples see. This repo cannot build components in place; this skill sets up a CI-equivalent tooling/ + components/ layout and runs the uwp (WinUI 2), wasdk and wasm (WinUI 3) legs. For generator changes with no consumer-visible effect, dotnet test on CommunityToolkit.Tooling.sln is enough.
---

# Validate tooling changes in a consumer-like layout

Mirrors the `new-experiment`, `project-template`, `package` and `wasm-linux` jobs of `.github/workflows/build.yml`. All commands below run on Windows.

## Prerequisites
- Visual Studio MSBuild on `PATH` (`GenerateSingleSolution.ps1` waits for a keypress otherwise): prepend `<VS>\MSBuild\Current\Bin\amd64` or use a Developer shell. .NET SDK per `global.json`; workloads and Windows SDK per `ReadMe.md` ("Build Requirements").
- `vstest.console.exe` from Visual Studio (`Common7\IDE\CommonExtensions\Microsoft\TestWindow\`); CI locates it with the installed `vswhere.exe -latest -find` and adds its directory to `GITHUB_PATH`.

## 1. Build the layout in a throwaway, short root (e.g. `C:\wt`)
The scripts mutate the `tooling` folder they run from, so never run them from your working checkout. Copy it, including uncommitted edits, into a *new* root (from the repo root: `robocopy . C:\wt\tooling /E /XD .git bin obj /XF .git`; the folder must be named `tooling`), then add what the consumer repos normally provide:
```powershell
mkdir C:\wt\components
copy C:\wt\tooling\.github\workflows\config\* C:\wt\
copy C:\wt\tooling\global.json C:\wt\
```
The root `nuget.config` is a *copy*: if a feed is unreachable, edit that copy only, never `.github/workflows/config/nuget.config` or anything in your checkout.

## 2. Create a test component from the template
```powershell
cd C:\wt\tooling\ProjectTemplate; dotnet new --install ./
cd C:\wt\components;             dotnet new ctk-component -n CiTestExp
```

## 3. Run each CI leg
Per leg, generate heads + solution, build, then test before moving to the next leg (generation deletes `heads/`):
```powershell
# one of:
& C:\wt\tooling\ProjectHeads\GenerateSingleSampleHeads.ps1 -MultiTargets uwp   -winui 2 -componentPath C:\wt\components\CiTestExp -Launch $false
& C:\wt\tooling\ProjectHeads\GenerateSingleSampleHeads.ps1 -MultiTargets wasdk -winui 3 -componentPath C:\wt\components\CiTestExp -Launch $false
& C:\wt\tooling\ProjectHeads\GenerateSingleSampleHeads.ps1 -MultiTargets wasm  -winui 3 -componentPath C:\wt\components\CiTestExp -Launch $false

cd C:\wt\components\CiTestExp
msbuild.exe CiTestExp.slnx /restore /nowarn:MSB4011 -p:Configuration=Release /m
```
The script reports failures with `Write-Error`/`Exit` (exit code 0): confirm the output says `Generated solution` and that the `.slnx` lists the leg's heads before building.

Tests for the uwp and wasdk legs, as in CI (from `C:\wt`; use `.Tests.wasdk.build.appxrecipe` for wasdk):
```powershell
vstest.console.exe .\components\CiTestExp\**\CiTestExp.Tests.uwp.build.appxrecipe /Framework:FrameworkUap10
```
If the WinAppSdk test host will not launch, check that the .NET runtime matching the test head's TFM is installed. The wasm leg has no tests.

## 4. Other CI checks
- Library-only wasm build (`wasm-linux` job; CI runs it on Linux, where `Build-Toolkit-Components.ps1` uses `dotnet build`), from `C:\wt`: `./tooling/GenerateAllSolution.ps1 -MultiTargets wasm -Launch $false`, then `./tooling/Build-Toolkit-Components.ps1 -Release -MultiTargets wasm`.
- The template itself (`project-template` job): run `GenerateSingleSampleHeads.ps1 -componentPath C:\wt\tooling\ProjectTemplate -Launch $false`, then `msbuild.exe ProjectTemplate.slnx /restore /nowarn:MSB4011 -p:Configuration=Debug` inside `ProjectTemplate\`.
- Packing (`package` job): from `C:\wt`, `mkdir packages/uwp, packages/winui, packages/uno`, then once per UI framework in the same tree (`uwp`, `winui`, `uno`) `./tooling/Build-Toolkit-Components.ps1 -UIFramework <ui> -Components CiTestExp -NupkgOutput ./packages/<ui> -Release` (CI packs `-MultiTargets wasm,wpf,linuxgtk` for `uno`, as the mobile targets need their workloads), each followed by `./tooling/Test-Toolkit-Package.ps1 -Path ./packages/<ui> -PackageId CommunityToolkit.<Uwp|WinUI|Uno>.CiTestExp -LibFolders <net10.0-windows10.0.26100 for uwp/winui, net10.0 for uno> -Dependencies <Microsoft.UI.Xaml|Microsoft.WindowsAppSDK.WinUI|Uno.WinUI>` (uwp and winui share the same lib folder, so the dependency is what tells them apart). Also run `./tooling/Test-Toolkit-Pack-Refusal.ps1 -Component CiTestExp`, which checks that packing WinUI and Uno together is refused by both the script and `EnsureSingleUIFrameworkPackage`. `Test-Toolkit-Package.ps1` also works on any local `.nupkg`.
- Script-only or props-only changes: also run the `Resolve-MultiTargets.ps1` inputs you touched (e.g. `-MultiTargets wasm -WinUIMajorVersion 2` must throw).

## 5. Clean up
- `dotnet new uninstall C:\wt\tooling\ProjectTemplate`: the template install is global (the `ct-tooling-heads` install is removed by the script unless it aborted).
- Delete `C:\wt`. If you did run scripts from a real checkout anyway, `git checkout -- MultiTarget/EnabledMultiTargets.props` and remove the ignored `heads/` and `MultiTarget/Generated/` output.
