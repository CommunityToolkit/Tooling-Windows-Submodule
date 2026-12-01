---
applyTo: "CommunityToolkit.Tooling.*/**"
---
# Source generators (SampleGen, TestGen, XamlNamedPropertyRelay)

- They are Roslyn generators/analyzers targeting `netstandard2.0` with `EnforceExtendedAnalyzerRules`, and each csproj pins an older `LangVersion` (SampleGen 11, the others 10): don't use newer C# syntax or APIs outside netstandard2.0, and don't change the TFM.
- `CommunityToolkit.Tooling.SampleGen` is also referenced as a *runtime* assembly (`ReferenceOutputAssembly="true"` in the heads and sample projects): its attributes and `Metadata` types are used by `CommunityToolkit.App.Shared` in every head, including wasm. Keep those types free of Roslyn-only dependencies.
- Diagnostics are tracked per project in `AnalyzerReleases.Unshipped.md` (IDs `TKSMPL*` for SampleGen, `LUITM*` for TestGen): add/change the row together with the descriptor in `Diagnostics/DiagnosticDescriptors.cs`.
- Tests (`*.Tests`, net8.0) drive the generators through in-memory compilations (`SampleGen.Tests/Helpers/TestHelpers.*`); add a case there for new SampleGen behavior.
