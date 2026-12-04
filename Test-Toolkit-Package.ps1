<#
.SYNOPSIS
    Verifies that a Community Toolkit NuGet package contains what is expected from it. Used by the CI, and handy to inspect packages locally.

.DESCRIPTION
    Each UI framework has its own set of packages (CommunityToolkit.Uwp.*, CommunityToolkit.WinUI.* and CommunityToolkit.Uno.*), and a package must only
    contain the target frameworks of its framework. This checks that the package has the expected id, that the folders under 'lib' are exactly the expected
    ones, that no file under 'lib' is an empty placeholder, and that it depends on the expected packages. It throws on the first mismatch.

    Packages of different UI frameworks can share their lib folders (Uwp and WinUI both use net10.0-windows10.0.26100), in which case what tells them apart
    are their dependencies (Microsoft.UI.Xaml for Uwp, Microsoft.WindowsAppSDK.WinUI for WinUI, Uno.WinUI for Uno).

.PARAMETER Path
    The package to verify: either a .nupkg file, or a folder that contains exactly one.

.PARAMETER PackageId
    The expected package id.

.PARAMETER LibFolders
    The expected folders under 'lib', and nothing else. These are the NuGet folder names, which drop the trailing '.0' of the MSBuild target framework
    (for example net10.0-windows10.0.26100 for net10.0-windows10.0.26100.0).

.PARAMETER Dependencies
    Package ids the package is expected to depend on, in any target framework group. This parameter is optional.

.EXAMPLE
    Test-Toolkit-Package.ps1 -Path ./packages/uno -PackageId CommunityToolkit.Uno.MyComponent -LibFolders net10.0 -Dependencies Uno.WinUI

    Verifies that the only package in './packages/uno' is CommunityToolkit.Uno.MyComponent, that it only has a 'lib/net10.0' folder, and that it depends on Uno.WinUI.

.NOTES
    The package is only read, so this works on any OS.
#>
Param (
    [Parameter(Mandatory = $true)]
    [string]$Path,

    [Parameter(Mandatory = $true)]
    [string]$PackageId,

    [Parameter(Mandatory = $true)]
    [string[]]$LibFolders,

    [string[]]$Dependencies = @()
)

Add-Type -AssemblyName System.IO.Compression.FileSystem

if (Test-Path -LiteralPath $Path -PathType Container) {
    $packages = @(Get-ChildItem -LiteralPath $Path -Filter *.nupkg)

    if ($packages.Count -ne 1) {
        throw "Expected a single package in '$Path', found $($packages.Count): $($packages.Name -join ', ')"
    }

    $package = $packages[0].FullName
}
elseif (Test-Path -LiteralPath $Path -PathType Leaf) {
    $package = (Resolve-Path -LiteralPath $Path).ProviderPath
}
else {
    throw "The package '$Path' doesn't exist."
}

$zip = [System.IO.Compression.ZipFile]::OpenRead($package)

try {
    $nuspecEntry = @($zip.Entries | Where-Object { $_.FullName -like '*.nuspec' -and $_.FullName -notlike '*/*' })

    if ($nuspecEntry.Count -ne 1) {
        throw "Expected a single .nuspec at the root of '$package', found $($nuspecEntry.Count)."
    }

    $reader = New-Object System.IO.StreamReader($nuspecEntry[0].Open())

    try {
        $nuspec = New-Object System.Xml.XmlDocument
        $nuspec.LoadXml($reader.ReadToEnd())
    }
    finally {
        $reader.Dispose()
    }

    # The nuspec namespace changes with the features a package uses, so the elements are matched by their local name
    $id = $nuspec.SelectSingleNode("//*[local-name()='metadata']/*[local-name()='id']").InnerText
    $dependencyIds = @($nuspec.SelectNodes("//*[local-name()='dependency']") | ForEach-Object { $_.GetAttribute('id') })

    $libFiles = @($zip.Entries | Where-Object { $_.FullName -like 'lib/*' -and $_.FullName -notlike '*/' })
    $actualFolders = @($libFiles | ForEach-Object { $_.FullName.Split('/')[1] } | Sort-Object -Unique)
    $emptyFiles = @($libFiles | Where-Object { $_.Length -eq 0 })

    Write-Output "$id"
    Write-Output "  lib folders: $($actualFolders -join ', ')"
    Write-Output "  dependencies: $($dependencyIds -join ', ')"

    if ($id -cne $PackageId) {
        throw "Expected the package id '$PackageId', found '$id'."
    }

    $missingFolders = @($LibFolders | Where-Object { $_ -notin $actualFolders })
    $unexpectedFolders = @($actualFolders | Where-Object { $_ -notin $LibFolders })

    if ($missingFolders.Count -gt 0 -or $unexpectedFolders.Count -gt 0) {
        throw "Expected '$id' to have exactly the lib folders '$($LibFolders -join ', ')' (missing: '$($missingFolders -join ', ')', unexpected: '$($unexpectedFolders -join ', ')')."
    }

    if ($emptyFiles.Count -gt 0) {
        throw "Found empty placeholder files in the lib folders of '$id': $($emptyFiles.FullName -join ', ')"
    }

    $missingDependencies = @($Dependencies | Where-Object { $_ -notin $dependencyIds })

    if ($missingDependencies.Count -gt 0) {
        throw "Expected '$id' to depend on '$($missingDependencies -join ', ')', found: '$($dependencyIds -join ', ')'."
    }
}
finally {
    $zip.Dispose()
}
