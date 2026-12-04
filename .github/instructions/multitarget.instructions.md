---
applyTo: "MultiTarget/**,ProjectHeads/**,ProjectTemplate/**/*.props,ProjectTemplate/**/*.csproj,ToolkitComponent.*.props,CommunityToolkit.App.Shared/**,CommunityToolkit.Tests.Shared/**,GlobalUsings*.cs"
---
# MultiTarget system rules

## How TFMs are produced
- Component csprojs have no `Sdk=` and no `TargetFrameworks`. They import the consumer's `Directory.Build.props`, set `ToolkitComponentName`, then import `ToolkitComponent.SourceProject.props` / `.SampleProject.props`. Those import `MultiTarget/Library.props` and then declare `<Sdk Name="Microsoft.NET.Sdk" />` (the SDK targets load at the end of that props file), so `TargetFrameworks` is already set when the SDK targets evaluate. Do not convert the csprojs to `<Project Sdk=...>` or reorder these imports. (Heads are ordinary `Sdk=` projects.)
- `TargetFrameworks` = *available* (`<MultiTarget>` in the project's `MultiTarget.props`, falling back to `MultiTarget/Defaults.props`) intersected with *enabled* (`EnabledMultiTargets.props`, written by `UseTargetFrameworks.ps1`). It is an output: never read it to decide behavior or set it per component. Branch on the identity properties (`IsUwp`, `IsWinAppSdk`, `IsUno`, `IsWasm`, ...) from `MultiTargetIdentifiers.props`, which are only meaningful in the per-TFM (inner) evaluation: the outer build has an empty `TargetFramework`, where several of them evaluate true spuriously.
- `wasm`, `wpf` and `linuxgtk` share one library TFM (added when any of them is available and any is enabled), and their `IsWasm`/`IsWpf`/`IsGtk` follow the *available* MultiTargets, so several can be true at once in that build (`__WASM__` and `__SKIA__` defined together). Don't write code assuming they are exclusive.
- TFM lists live in `AvailableTargetFrameworks.props`; package versions in `MultiTarget/PackageReferences/*.props` and `ProjectHeads/*.props`. `App.Head.Uno.props` pins `Uno.WinUI.Lottie` separately from `CommonUnoPackageVersion` in `Uno.props`: check it when bumping Uno.
- Modern .NET targets are `net10.0` only (`net10.0-windows10.0.26100.0` for uwp/wasdk); `netstandard2.0` is the only other TFM. Keep `Uno.Wasm.Bootstrap` in `App.Head.Wasm.props` on the major version of the wasm TFM: an older one expects another SDK's boot layout and the app hangs on the splash screen. Don't add `WasmShellExtraEmccFlags` (or anything else needing native relink) there: Bootstrap then requires the `wasm-tools` workload, which CI doesn't install.

## uwp vs wasdk
- Both use the same TFM lists, so the TFM cannot tell them apart. `IsUwp`/`IsWinAppSdk` therefore also require the MultiTarget to be in `EnabledMultiTargets`. A component's `<MultiTarget>` normally lists *both*; only the *enabled* list must never contain both.
- `Resolve-MultiTargets.ps1` (called by the entry scripts) is what resolves a request into a valid enabled set for WinUI 2 or 3. `UseTargetFrameworks.ps1` does not (its default is `uwp,wasdk,wasm`), so never call it directly with both.
- `PackageIdVariant` (`WinUI.PackageIdVariant.props`) is derived from `EnabledMultiTargets`, not the TFM, because the outer build has no `TargetFramework`. Override by setting `PackageIdVariant`. `PackageIdPrefix` comes from the consumer's `Directory.Build.props`; the tooling CI config sets none, so package ids there start with `.WinUI.`/`.Uwp.`: expected, don't add a fallback.
- `WinUIMajorVersion` is per TFM: 2 for UWP, 3 for WinAppSdk and Uno, unset for netstandard (`0` exists only as a script parameter). `WINUI2`/`WINUI3` are only defined when `HasWinUI` is true, and UWP can opt out with `HasWinUI2=false`.
- `GlobalUsings_WinUI.cs` injects `Windows.UI.Xaml.*` or `Microsoft.UI.Xaml.*` usings depending on `WINAPPSDK`: don't add those usings by hand in multi-targeted code, and prefix WinUI 2 library controls (`NavigationView`, `ItemsRepeater`) with `MUXC.` in C#.

## Heads
- Only `wasm` and `wasdk` have sample heads. `uwp` has only a test head (no UWP gallery). `wpf`, `linuxgtk`, `macos`, `ios`, `android` have no heads, so the scripts' "No project head ... Skipping" warning is expected.
- Single-component heads: `ProjectHeads/SingleComponent` is a dotnet template (`ct-tooling-heads`) that `GenerateSingleSolution.ps1` instantiates into `<component>/heads` on every run, deleting the folder first. Fix the template, never the generated copy.
- All-components heads import `MultiTarget/Generated/*.props` (app heads only `*.Samples.props`/`*.Source.props`, the test heads all of them), generated per run by `GenerateAllProjectReferences.ps1` from the `*.props.template` files. Project references bake the component's MultiTarget in as `'true'`/`'false'` literals; the shared-test import template hard-codes WinAppSdk only, so the all-components UWP test head imports no component tests.
- Heads set their own identity properties (`IsWasm`, `IsUwp`, `WinUIMajorVersion`, ...) and use the first entry of the relevant TFM list.
- Test head assembly names must be `<Name>.Tests.Uwp` and `<Name>.Tests.WinAppSdk` (not `Wasdk`): `ToolkitComponent.SourceProject.props` grants `InternalsVisibleTo` to exactly those names. (The `.appxrecipe` files are named after the *project*, e.g. `.Tests.Wasdk.build.appxrecipe`.)
- Don't bump the shared test-head MSTest 2.x default in `Tests.Head.props`: component tests are written against it. The UWP head overrides it separately in `Tests.Head.Uwp.props`.
- The all-components (gallery) heads only feed the generator sample markdown for components whose MultiTarget includes the head's identifier (`AddMultiTargetCompatibleSampleDocs.targets` + the inline C# task in `Tasks/CheckMultiTarget.props`, whose header lists inline-task restrictions).

## Shared projects
- `CommunityToolkit.App.Shared` and `CommunityToolkit.Tests.Shared` are shared projects (`.projitems`) compiled into the sample app heads and the test heads respectively, so code must build for every platform those heads cover (UWP/WinUI 2, WinAppSdk, Uno). Their files are listed explicitly in the `.projitems`: add/remove entries by hand.

## Keep in sync (duplicated on purpose or by accident)
- The MultiTarget list is repeated in `ValidateSet(...)` attributes and hard-coded arrays across the root and `MultiTarget/` scripts, `Test-Component-Support.ps1`'s per-WinUI lists, and the `.props`/`.template` files. Grep `'wasm', 'uwp'` and `ValidateSet` when adding or renaming a MultiTarget.
- The "sample falls back to src, then Defaults" lookup is implemented separately in `AvailableMultiTargets.props`, `Get-MultiTargets.ps1` and `CheckMultiTarget.props`, and they differ in details (`CheckMultiTarget.props` reads `sample/`, singular, so a samples-level `MultiTarget.props` is ignored there). Keep behavior consistent when changing one.
- `Get-MultiTargets.ps1` and `CheckMultiTarget.props` read `<MultiTarget>` with a regex, so it must be a literal: no conditions or property references.
