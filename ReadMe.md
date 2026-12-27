
# Community Toolkit Tooling

![Windows Community Toolkit Tooling image](CommunityToolkit-Tooling.png)

This repository contains the tooling infrastructure for other Community Toolkit projects, like the [Windows Community Toolkit](https://aka.ms/toolkit/windows) and the [Windows Community Toolkit Labs](https://aka.ms/toolkit/labs/windows).

## Build Requirements

- Visual Studio 2026 (UWP & Desktop Workloads for .NET)
- .NET 10 SDK (version specified in `global.json`)
- Windows App SDK
- Windows SDK 26100
- The `wasm-tools` .NET workload, to build the Uno WebAssembly sample head (`dotnet workload install wasm-tools`, or run `uno-check`)

## Generating solutions

Solutions are generated as `.slnx` files by PowerShell scripts, there is no need to maintain solution files by hand:

- `GenerateSingleSolution.ps1` (usually run through a component's `OpenSolution.bat`) generates the sample heads and a solution for a single component.
- `GenerateAllSolution.ps1` generates `CommunityToolkit.AllComponents.slnx`, with all components and the all-up sample app heads.

Both use `GenerateSolutionFile.ps1` to write the solution file. Generated solutions are opened in Visual Studio automatically on Windows, pass `-Launch $false` to avoid that. Single component solutions also include the projects referenced by the component's projects (such as other components), as Visual Studio needs them to restore the solution; pass `-IncludeReferencedProjects:$false` to skip this. `GenerateAllSolution.ps1` only does it when passing `-IncludeReferencedProjects`. Adding referenced projects evaluates every project with MSBuild, which takes a little while. Opening `.slnx` files requires Visual Studio 2022 17.13 or later, or the .NET 9 SDK (or later) to build from the command line.

## 📄 Code of Conduct

This project has adopted the code of conduct defined by the [Contributor Covenant](http://contributor-covenant.org/)
to clarify expected behavior in our community.
For more information see the [.NET Foundation Code of Conduct](CODE_OF_CONDUCT.md).

## 🏢 .NET Foundation

This project is supported by the [.NET Foundation](http://dotnetfoundation.org).

## 🏆 Contributors

[![Toolkit Contributors](https://contrib.rocks/image?repo=CommunityToolkit/Tooling-Windows-Submodule)](https://github.com/CommunityToolkit/Tooling-Windows-Submodule/graphs/contributors)

Made with [contrib.rocks](https://contrib.rocks).
