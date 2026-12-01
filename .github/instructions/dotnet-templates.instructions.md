---
applyTo: "ProjectTemplate/**,ProjectHeads/SingleComponent/**"
---
# dotnet templates (`ctk-component`, `ct-tooling-heads`)

- Both have `sourceName` `ProjectTemplate`: every occurrence in file names *and* contents is replaced by the new component's name.
- Every instance GUID in a template (shproj `ProjectGuid`/`SharedGUID`, manifest `PhoneProductId`) must be listed under `guids` in its `.template.config/template.json`, otherwise all generated components share it.
- Components must live at `<consumer root>/components/<Name>`: `OpenSolution.bat`, the scripts and the generators assume that folder layout ("One or more projects in the solution were not loaded correctly" otherwise).
- Names longer than 32 characters fail WinAppSDK deployment (`DEP0600`).
- XAML in `src`/`samples` is auto-included (`WinUI.AutoIncludeXamlPages.props`): don't add `<Page Include>` items there. Shared test projects are different: `tests/*.projitems` lists files explicitly, so new test files/XAML must be added by hand.
- Sample docs are discovered by the SampleGen generator: markdown front matter plus `> [!SAMPLE <id>]` placeholders that must match a `[ToolkitSample(id: ...)]`. By default an unreferenced sample or a markdown file without samples only warns (`TKSMPL0013`/`TKSMPL0014`); an unknown sample id or a missing required front matter field is an error.
