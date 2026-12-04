<#
.SYNOPSIS
    Verifies that packing the MultiTargets of more than one UI framework together is refused. Used by the CI.

.DESCRIPTION
    Each UI framework has its own set of packages (see MultiTarget/ReadMe.md), so a package must never contain the target frameworks of more than one of them.
    This checks the two places that refuse to pack them together, which fail in seconds:
    - Build-Toolkit-Components.ps1, which refuses to pack the MultiTargets of WinUI 3 (wasdk and Uno) together.
    - The EnsureSingleUIFrameworkPackage MSBuild target, which fails packing a project whose enabled MultiTargets (wasm and wasdk) span more than one framework.

    The component must list both wasm and wasdk in its <MultiTarget>, as the component from the template does.

.PARAMETER Component
    The name of the component to check, which must be in the components folder.

.EXAMPLE
    Test-Toolkit-Pack-Refusal.ps1 -Component MyComponent
#>
Param (
    [Parameter(Mandatory = $true)]
    [string]$Component
)

# Both refusals contain this text
$expectedMessage = 'more than one UI framework'

$message = $null

try {
    & "$PSScriptRoot/Build-Toolkit-Components.ps1" -MultiTargets all -WinUIMajorVersion 3 -Components $Component -NupkgOutput ([System.IO.Path]::GetTempPath()) -Release
}
catch {
    $message = $_.Exception.Message
}

if ($null -eq $message) {
    throw "Build-Toolkit-Components.ps1 should refuse to pack the WinUI and Uno MultiTargets together."
}

if ($message -notlike "*$expectedMessage*") {
    throw "Build-Toolkit-Components.ps1 refused to pack the WinUI and Uno MultiTargets for an unexpected reason: $message"
}

Write-Output "Build-Toolkit-Components.ps1 refused to pack the WinUI and Uno MultiTargets together."

$project = @(Get-ChildItem "$PSScriptRoot/../components/$Component/src/*.csproj")

if ($project.Count -ne 1) {
    throw "Expected a single project in the source folder of the '$Component' component, found $($project.Count)."
}

# The guard runs before GenerateNuspec and its dependencies (which include Build), so this fails without needing to restore or build the project
$msbuildArgs = @($project[0].FullName, '-nologo', '-nowarn:MSB4011', '-t:GenerateNuspec', '-p:EnabledMultiTargets=wasm%3Bwasdk%3B')

# MSBuild reports its errors on the standard output, so it is the only stream to capture
if ($PSVersionTable.Platform -eq 'Unix') {
    $output = dotnet msbuild $msbuildArgs | Out-String
}
else {
    $output = msbuild $msbuildArgs | Out-String
}

$exitCode = $LASTEXITCODE

if ($exitCode -eq 0 -or $output -notlike "*$expectedMessage*") {
    throw "MSBuild should refuse to pack the wasm and wasdk MultiTargets together (exit code $exitCode):`n$output"
}

Write-Output "MSBuild refused to pack the wasm and wasdk MultiTargets together."

# MSBuild failing was expected: reset the exit code, or the CI would fail the step with it
$global:LASTEXITCODE = 0
