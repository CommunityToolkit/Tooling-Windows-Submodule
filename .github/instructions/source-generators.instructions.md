---
applyTo: "CommunityToolkit.Tooling.*/**"
---
# Source generators (SampleGen, TestGen, XamlNamedPropertyRelay)

- They are Roslyn generators/analyzers targeting `netstandard2.0` with `EnforceExtendedAnalyzerRules`, and each generator csproj pins an older `LangVersion` than the test projects: don't use newer C# syntax or APIs outside netstandard2.0, and don't change the TFM.
- The generators are referenced both as analyzers *and* as runtime assemblies (`ReferenceOutputAssembly="True"` in heads and sample projects). Their public types ship into the apps: SampleGen attributes and `Metadata` types are used by `CommunityToolkit.App.Shared` in every sample head (including wasm), and TestGen's `[UIThreadTestMethod]` by the test heads. Keep those types free of Roslyn-only dependencies.
- Diagnostics are tracked per project in `AnalyzerReleases.Unshipped.md` (IDs `TKSMPL*` for SampleGen, `LUITM*` for TestGen): add/change the row together with the descriptor in `Diagnostics/DiagnosticDescriptors.cs`.
- Tests drive the generators through in-memory compilations (`SampleGen.Tests/Helpers/TestHelpers.*`); add a case there for new SampleGen behavior. `XamlNamedPropertyRelay` has no test project.
- The test projects target `net10.0`, matching the SDK pinned in `global.json`; the generators themselves stay on `netstandard2.0`.
