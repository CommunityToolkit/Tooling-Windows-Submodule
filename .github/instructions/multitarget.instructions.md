---
applyTo: "MultiTarget/**,ProjectHeads/**,ProjectTemplate/**,ToolkitComponent.*.props"
---
# MultiTarget system rules

## How TFMs are produced
- Component csprojs have no `Sdk=` and no `TargetFrameworks`. They import the consumer's `Directory.Build.props`, set `ToolkitComponentName`, then import `ToolkitComponent.SourceProject.props` / `.SampleProject.props`. Those import `MultiTarget/Library.props` *before* `<Sdk Name="Microsoft.NET.Sdk" />`, so the TFMs exist before the SDK evaluates. Do not convert them to `<Project Sdk=...>` or reorder the imports. (Heads are ordinary `Sdk=` projects.)
- `TargetFrameworks` = *available* (`<MultiTarget>` in the project's `MultiTarget.props`; samples fall back to `../src/MultiTarget.props`, then `MultiTarget/Defaults.props`) intersected with *enabled* (`EnabledMultiTargets.props`, written by `UseTargetFrameworks.ps1`). It is an output: never read it to decide behavior or set it per component. Branch on identity properties (`IsUwp`, `IsWinAppSdk`, `IsUno`, `IsWasm`, ...) from `MultiTargetIdentifiers.props`.
- Uno targets are enabled only through MultiTargets, never by declaring Uno TFMs in a component. `netstandard` combined with an Uno target is a build error (`MultiTargetCompatabilityCheck`).
- TFM lists live in `AvailableTargetFrameworks.props`; package versions in `MultiTarget/PackageReferences/*.props` and `ProjectHeads/*.props`. `App.Head.Uno.props` pins `Uno.WinUI.Lottie` separately from `CommonUnoPackageVersion` in `Uno.props`, so bump them together.

## uwp vs wasdk
- Both use the same TFM lists, so the TFM cannot tell them apart. `IsUwp`/`IsWinAppSdk` therefore also require the MultiTarget to be in `EnabledMultiTargets`. A component's `<MultiTarget>` normally lists *both*; only the *enabled* list must never contain both.
- Exclusivity is enforced by `Resolve-MultiTargets.ps1`, which the entry scripts call. `UseTargetFrameworks.ps1` does not (its default is `uwp,wasdk,wasm`), so never call it directly with both.
- `PackageIdVariant` (`WinUI.PackageIdVariant.props`) is derived from `EnabledMultiTargets`, not the TFM, because the outer build has no `TargetFramework`. Override by setting `PackageIdVariant`. `PackageIdPrefix` comes from the consumer's `Directory.Build.props`; the tooling CI config sets none, so package ids there start with `.WinUI.`: expected, don't add a fallback.
- `WinUIMajorVersion` is per TFM: 2 for UWP, 3 for WinAppSdk and Uno, unset for netstandard (`0` exists only as a script parameter). `WINUI2` is defined only when `HasWinUI` is true, and UWP can opt out of it with `HasWinUI2=false`.
## Heads
- Only `wasm` and `wasdk` have sample heads. `uwp` has only a test head (no UWP gallery). `wpf`, `linuxgtk`, `macos`, `ios`, `android` have no heads, so the scripts' "No project head ... Skipping" warning is expected.
- Single-component heads: `ProjectHeads/SingleComponent` is a dotnet template (`ct-tooling-heads`) that `GenerateSingleSolution.ps1` instantiates into `<component>/heads` on every run, deleting the folder first. Fix the template, never the generated copy.
- All-components heads import `MultiTarget/Generated/*.props`, produced by `GenerateAllProjectReferences.ps1` from the `*.props.template` files with each component's MultiTarget baked in as `'true'`/`'false'` literals. They are regenerated per run.
- Heads set their own identity properties (`IsWasm`, `IsUwp`, `WinUIMajorVersion`, ...) and use the first entry of the relevant TFM list.
- Keep `UnoRuntimeIdentifier=WebAssembly` in `App.Head.Wasm.props`: the TFM is set late, so without it Uno deploys the reference `Uno.UI.dll` and the app stalls on the splash screen (documented in the file).
- Test head assembly names must be `<Name>.Tests.Uwp` and `<Name>.Tests.WinAppSdk` (not `Wasdk`): `ToolkitComponent.SourceProject.props` grants `InternalsVisibleTo` to exactly those names. (The `.appxrecipe` files are named after the *project*, e.g. `.Tests.Wasdk.build.appxrecipe`.)
- Don't bump the shared test-head MSTest 2.x default in `Tests.Head.props`: component tests are written against it. The UWP head overrides it separately in `Tests.Head.Uwp.props`.
- Gallery heads only pick up sample markdown for components whose MultiTarget includes the head's identifier (`AddMultiTargetCompatibleSampleDocs.targets`, inline C# task in `Tasks/CheckMultiTarget.props`; that file's header lists inline-task restrictions).

## Keep in sync (duplicated on purpose or by accident)
- The MultiTarget list is repeated in `ValidateSet(...)` attributes and hard-coded arrays across the root and `MultiTarget/` scripts, `Test-Component-Support.ps1`'s per-WinUI lists, and the `.props`/`.template` files. Grep `'wasm', 'uwp'` and `ValidateSet` when adding or renaming a MultiTarget.
- The "samples fall back to src, then Defaults" resolution exists three times: `AvailableMultiTargets.props`, `Get-MultiTargets.ps1` and `CheckMultiTarget.props`. Change all together.
- `Get-MultiTargets.ps1` and `CheckMultiTarget.props` read `<MultiTarget>` with a regex, so it must be a single-line literal: no conditions or property references.
