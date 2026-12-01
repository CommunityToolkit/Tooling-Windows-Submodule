---
applyTo: "ProjectTemplate/**,ProjectHeads/SingleComponent/**"
---
# dotnet templates (`ctk-component`, `ct-tooling-heads`)

- Both are `dotnet new` templates with `sourceName` `ProjectTemplate`: every occurrence in file names *and* contents is replaced by the new component's name. A head is classified as the template's own by `MSBuildProjectName.StartsWith('ProjectTemplate')` (`MultiTargetIdentifiers.props`), so never name a component `ProjectTemplate*` and don't rename the template's heads.
- Every GUID in a template (shproj `ProjectGuid`/`SharedGUID`, manifest ids) must be listed under `guids` in its `.template.config/template.json`, otherwise all generated components share it.
- A component must be generated directly inside the consumer's `components/` folder: generated projects and `OpenSolution.bat` use `..\..\tooling` relative paths ("One or more projects in the solution were not loaded correctly" otherwise).
- Component names are limited to 32 characters (WinAppSDK `DEP0600`).
- The source project's `RootNamespace` carries an `Rns` suffix on purpose: required for namespaces shared across projects (Labs-Windows issue 152, referenced in the csproj).
- Sample docs are discovered by the SampleGen generator: markdown front matter plus `> [!SAMPLE <id>]` placeholders that must match a `[ToolkitSample(id: ...)]`. An unreferenced sample or a markdown file without samples only warns (`TKSMPL0013`/`TKSMPL0014`), a bad id or missing front matter field errors.
