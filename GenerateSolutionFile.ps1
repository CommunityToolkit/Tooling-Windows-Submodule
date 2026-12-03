<#
.SYNOPSIS
    Generates a .slnx solution file for a set of Community Toolkit projects.

.DESCRIPTION
    Shared by GenerateAllSolution.ps1 and GenerateSingleSolution.ps1. This is intentionally not a general purpose
    solution generator, it only supports what the Toolkit components need:

    - Projects are grouped into solution folders mirroring their location under the repository root.
    - The solution exposes the 'Any CPU', 'x64', 'x86' and 'ARM64' platforms. Projects that target Windows
      (UWP and WinAppSdk) are mapped to the matching platform ('Any CPU' maps to 'x64'). Other projects keep their default platform.
    - Deployable projects (the sample app heads) are flagged to be deployed.
    - Shared repository files (.editorconfig, settings.xamlstyler, markdown files and the tooling GlobalUsings files)
      are added to a 'Solution Items' folder.

.PARAMETER OutputPath
    The path of the .slnx file to generate. An existing file is overwritten.

.PARAMETER Projects
    The projects to include in the solution (.csproj, .shproj, etc...).

.PARAMETER PlatformSpecificProjects
    The subset of Projects that target Windows and need to be mapped to a specific platform (x64, x86 or ARM64).

.PARAMETER DeployableProjects
    The subset of Projects that should be deployed when running the solution.

.PARAMETER RootDirectory
    The root directory of the repository using the tooling. Used to build the solution folders and to find the solution items.
    Defaults to the parent directory of the tooling, as the tooling is expected to live in a 'tooling' folder in the repository root.

.PARAMETER IncludeReferencedProjects
    Also adds the projects referenced (directly or indirectly) by the included projects.
    This needs to evaluate every project with MSBuild for all of its target frameworks, which is slow (a few seconds per project).

.PARAMETER Launch
    Opens the generated solution (using the default application for .slnx files) when running on Windows.

.PARAMETER UseDiagnostics
    Prints the contents of the generated solution file.

.OUTPUTS
    None. The full path of the generated solution file is written to the host.
#>
[CmdletBinding()]
Param (
    [Parameter(Mandatory = $true)]
    [string]$OutputPath,

    [Parameter(Mandatory = $true)]
    [string[]]$Projects,

    [string[]]$PlatformSpecificProjects = @(),

    [string[]]$DeployableProjects = @(),

    [string]$RootDirectory = (Join-Path $PSScriptRoot '..'),

    [switch]$IncludeReferencedProjects,

    [switch]$Launch,

    [switch]$UseDiagnostics
)

$ErrorActionPreference = 'Stop'

# The platforms exposed by the solution, and the platform each one is built as for Windows specific projects.
$solutionPlatforms = [ordered]@{ 'Any CPU' = 'x64'; 'ARM64' = 'ARM64'; 'x64' = 'x64'; 'x86' = 'x86' }

$isWindowsPlatform = [System.IO.Path]::DirectorySeparatorChar -eq '\'
$pathComparison = if ($isWindowsPlatform) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }

function Resolve-FullPath([string]$Path) {
    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
}

function Get-PathSegments([string]$Path) {
    return @($Path -split '[\\/]' | Where-Object { $_ -ne '' })
}

# Gets the path of $To relative to the directory $From, using forward slashes. Not using Path.GetRelativePath for Windows PowerShell.
function Get-RelativePath([string]$From, [string]$To) {
    $fromSegments = Get-PathSegments $From
    $toSegments = Get-PathSegments $To

    $common = 0
    while ($common -lt $fromSegments.Count -and
           $common -lt $toSegments.Count -and
           [string]::Equals($fromSegments[$common], $toSegments[$common], $pathComparison)) {
        $common++
    }

    # Different drives or network shares can't be expressed as a relative path
    if ($common -eq 0 -and $isWindowsPlatform) {
        return $To.Replace('\', '/')
    }

    $segments = @('..') * ($fromSegments.Count - $common)
    if ($common -lt $toSegments.Count) {
        $segments += $toSegments[$common..($toSegments.Count - 1)]
    }

    return $segments -join '/'
}

$root = (Resolve-FullPath $RootDirectory).TrimEnd('\', '/')
$outputFullPath = Resolve-FullPath $OutputPath
$outputDirectory = Split-Path $outputFullPath -Parent

# Gets the solution folder for a project: the directory containing the project's own directory, relative to the root
# (for example 'components/MyComponent' for 'components/MyComponent/src/MyComponent.csproj').
function Get-SolutionFolder([string]$ProjectPath) {
    $relativeDirectory = Get-RelativePath $root (Split-Path (Split-Path $ProjectPath -Parent) -Parent)

    if ($relativeDirectory -eq '' -or $relativeDirectory -eq '..' -or $relativeDirectory.StartsWith('../')) {
        return $null
    }

    return $relativeDirectory
}

function Test-PathInList([string]$Path, [string[]]$List) {
    foreach ($item in $List) {
        if ([string]::Equals((Resolve-FullPath $item), $Path, $pathComparison)) {
            return $true
        }
    }

    return $false
}

# Collect and validate the projects, ignoring duplicates
$entries = [System.Collections.Generic.List[object]]::new()
$seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($project in $Projects) {
    $projectPath = Resolve-FullPath $project

    if (-not (Test-Path -LiteralPath $projectPath -PathType Leaf)) {
        throw "Project '$projectPath' does not exist."
    }

    if (-not $seen.Add($projectPath)) {
        continue
    }

    $entries.Add([pscustomobject]@{
        Path = $projectPath
        Folder = Get-SolutionFolder $projectPath
        PlatformSpecific = Test-PathInList $projectPath $PlatformSpecificProjects
        Deployable = Test-PathInList $projectPath $DeployableProjects
    })
}

# Gets the full paths of the projects referenced by a project, for all of its target frameworks (a ProjectReference
# can be conditioned on the target framework). This evaluates the project with MSBuild, which takes a few seconds.
function Get-ReferencedProjects([string]$ProjectPath) {
    function Invoke-Evaluation([string[]]$Arguments) {
        # Windows PowerShell turns any native command stderr output (including MSBuild warnings) into terminating errors otherwise
        $previousPreference = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $output = @(& dotnet msbuild $ProjectPath -nologo -v:q @Arguments 2>$null)
        }
        finally {
            $ErrorActionPreference = $previousPreference
        }

        $start = [array]::IndexOf($output, '{')
        if ($start -lt 0) {
            return $null
        }

        return ($output[$start..($output.Count - 1)] -join "`n") | ConvertFrom-Json
    }

    $outer = Invoke-Evaluation @('-getProperty:TargetFrameworks', '-getItem:ProjectReference')
    if ($null -eq $outer) {
        Write-Warning "Could not evaluate '$ProjectPath', its project references won't be added to the solution."
        return @()
    }

    $references = @($outer.Items.ProjectReference)
    foreach ($framework in @($outer.Properties.TargetFrameworks -split ';' | Where-Object { $_ -ne '' })) {
        $inner = Invoke-Evaluation @("-p:TargetFramework=$framework", '-getItem:ProjectReference')
        if ($null -ne $inner) {
            $references += @($inner.Items.ProjectReference)
        }
    }

    return @($references | Where-Object { $_.FullPath -and $_.FullPath -notlike '*.shproj' } | ForEach-Object { $_.FullPath })
}

# Add the projects referenced (directly or not) by the included ones, like the solution is expected to have
# them to edit and debug them. Referenced projects of Windows projects are mapped to a specific platform as well.
if ($IncludeReferencedProjects) {
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $entry = $entries[$i]

        if ($entry.Path -notlike '*.csproj') {
            continue
        }

        foreach ($reference in (Get-ReferencedProjects $entry.Path)) {
            $referencePath = Resolve-FullPath $reference

            if ((Test-Path -LiteralPath $referencePath -PathType Leaf) -and $seen.Add($referencePath)) {
                $entries.Add([pscustomobject]@{
                    Path = $referencePath
                    Folder = Get-SolutionFolder $referencePath
                    PlatformSpecific = $entry.PlatformSpecific
                    Deployable = $false
                })
            }
        }
    }
}

# Files shared by all solutions, matching what is available in the repository root (when using the tooling as a 'tooling' submodule) and tooling folders
$solutionItems = @()
if (Test-Path -LiteralPath (Join-Path $root 'tooling') -PathType Container) {
    $solutionItems += Get-ChildItem -LiteralPath $root -File -Force |
        Where-Object { $_.Name -in @('.editorconfig', 'settings.xamlstyler') -or $_.Name -like '*.md' }
}
$solutionItems += Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'GlobalUsings*.cs'

$settings = [System.Xml.XmlWriterSettings]::new()
$settings.Indent = $true
$settings.IndentChars = '  '
$settings.OmitXmlDeclaration = $true
$settings.Encoding = [System.Text.UTF8Encoding]::new($false)

$writer = [System.Xml.XmlWriter]::Create($outputFullPath, $settings)
try {
    $writer.WriteStartElement('Solution')

    $writer.WriteStartElement('Configurations')
    foreach ($platform in $solutionPlatforms.Keys) {
        $writer.WriteStartElement('Platform')
        $writer.WriteAttributeString('Name', $platform)
        $writer.WriteEndElement()
    }
    $writer.WriteEndElement()

    if ($solutionItems.Count -gt 0) {
        $writer.WriteStartElement('Folder')
        $writer.WriteAttributeString('Name', '/Solution Items/')
        foreach ($item in ($solutionItems | Sort-Object FullName)) {
            $writer.WriteStartElement('File')
            $writer.WriteAttributeString('Path', (Get-RelativePath $outputDirectory $item.FullName))
            $writer.WriteEndElement()
        }
        $writer.WriteEndElement()
    }

    # Projects outside of any folder first, then each folder in order
    $groups = $entries | Group-Object { if ($_.Folder) { $_.Folder } else { '' } } | Sort-Object Name

    foreach ($group in $groups) {
        if ($group.Name -ne '') {
            $writer.WriteStartElement('Folder')
            $writer.WriteAttributeString('Name', "/$($group.Name)/")
        }

        foreach ($entry in ($group.Group | Sort-Object Path)) {
            $writer.WriteStartElement('Project')
            $writer.WriteAttributeString('Path', (Get-RelativePath $outputDirectory $entry.Path))

            if ($entry.PlatformSpecific) {
                foreach ($platform in $solutionPlatforms.Keys) {
                    $writer.WriteStartElement('Platform')
                    $writer.WriteAttributeString('Solution', "*|$platform")
                    $writer.WriteAttributeString('Project', $solutionPlatforms[$platform])
                    $writer.WriteEndElement()
                }
            }

            if ($entry.Deployable) {
                $writer.WriteStartElement('Deploy')
                $writer.WriteEndElement()
            }

            $writer.WriteEndElement()
        }

        if ($group.Name -ne '') {
            $writer.WriteEndElement()
        }
    }

    $writer.WriteEndElement()
}
finally {
    $writer.Dispose()
}

Write-Host "Generated solution $outputFullPath with $($entries.Count) projects"

if ($UseDiagnostics) {
    Get-Content -LiteralPath $outputFullPath | Write-Host
}

if ($Launch -and $isWindowsPlatform) {
    try {
        Invoke-Item -LiteralPath $outputFullPath
    }
    catch {
        Write-Warning "Could not open $outputFullPath, open it manually. $_"
    }
}
