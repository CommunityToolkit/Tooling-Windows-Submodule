# CommunityToolkit MultiTarget System
Simplified targeting, packaging and deployment of an application and it's supporting libraries.

> **Note** The MultiTarget system is not designed to be used outside the Windows Community Toolkit or Toolkit Labs.

## MultiTarget MSBuild Property

`<MultiTarget>` is a custom property that indicates which target a component is designed to be built for / run on.

The supplied targets are used to create project references, generate solution files, enable/disable TargetFrameworks, build nuget packages, and more.

### Basic usage

Create a `MultiTarget.props` file in the root of your source project to change the platform targets for your component. This will be picked up automatically by your sample project, unless it has a `MultiTarget.props` of its own defined.

By default, all available targets are enabled:
```xml
<Project>
    <PropertyGroup>
        <MultiTarget>uwp;wasdk;wpf;wasm;linuxgtk;macos;ios;android;</MultiTarget>
    </PropertyGroup>
</Project>
```

For example, to only target UWP, WASM and Android:

```xml
<Project>
    <PropertyGroup>
        <MultiTarget>uwp;wasm;android</MultiTarget>
    </PropertyGroup>
</Project>
```

> **Note** WinUI 2 is only supported by the `uwp` target. All other targets (`wasdk` and the Uno Platform ones: `wasm`, `wpf`, `linuxgtk`, `macos`, `ios`, `android`) use WinUI 3. Since `uwp` and `wasdk` share the same TargetFrameworks, they can't be enabled at the same time: the `-WinUIMajorVersion` parameter of the build and solution generation scripts selects between them. `-WinUIMajorVersion 3` enables both `wasdk` and the Uno targets, which is fine for solutions but not for packing (see [NuGet Packages](#nuget-packages)).


## ProjectReference Generation

The script `GenerateAllProjectReferences.ps1` will scan for toolkit components and generate `.props` files for each.

## NuGet Packages

The `<MultiTarget>` property is used to define the `TargetFrameworks` supported by that project. Projects packed into a NuGet packages will reflect this. 

Each UI framework has its own set of packages, and a package only contains the TargetFrameworks of its framework (there are no empty placeholder folders):

| Package id | MultiTargets | `lib` folders |
|---|---|---|
| `CommunityToolkit.Uwp.*` | `uwp` | `net10.0-windows10.0.26100` |
| `CommunityToolkit.WinUI.*` | `wasdk` | `net10.0-windows10.0.26100` |
| `CommunityToolkit.Uno.*` | `wasm`, `wpf`, `linuxgtk`, `macos`, `ios`, `android` | `net10.0` (shared by `wasm`, `wpf` and `linuxgtk`), and the mobile ones, whose folder names carry the platform version (`net10.0-maccatalyst<version>`, `net10.0-ios<version>`, `net10.0-android<version>`, for example `net10.0-android36.0`) |

`netstandard` is not tied to a UI framework: its `lib/netstandard2.0` goes in the Uwp and WinUI packages, or in the package of a component that only targets `netstandard`. It is never packed with Uno, and a component can't list it next to an Uno target. A component that lists `netstandard` next to both `uwp` and `wasdk` gets the same binary in both packages.

The package id is `$(PackageIdPrefix).$(PackageIdVariant).$(ToolkitComponentName)` by default, where `PackageIdVariant` (`Uwp`, `WinUI` or `Uno`) follows the enabled MultiTargets. Packing fails if they span more than one UI framework, so pack once per framework, selecting it with `-UIFramework` (`none` is for components that only target `netstandard`):

```powershell
foreach ($ui in 'uwp', 'winui', 'uno', 'none') {
    ./tooling/Build-Toolkit-Components.ps1 -UIFramework $ui -NupkgOutput ./packages -Release
}
```

> **Note** Apps that target both Uno and Windows (e.g. a single-project Uno app with a `net10.0-windows10.0.*` target) must reference the Uno packages only for the Uno targets and the WinUI packages for their Windows target, using a condition on `TargetFramework`/`$(TargetPlatformIdentifier)`: the Uno packages have no Windows assets, so NuGet would otherwise pick their `net10.0` assembly for the Windows target.
