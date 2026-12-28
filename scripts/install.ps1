param(
    [string]$RepoUrl = "https://github.com/supercai0125/quick-snap-chat.git"
)

$ErrorActionPreference = "Stop"

$targetDir = Join-Path $env:USERPROFILE ".gemini\config\plugins\quick-snap-chat"
$parentDir = Split-Path -Parent $targetDir
if (-not (Test-Path -LiteralPath $parentDir)) {
    New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
}

# If run from a cloned copy of the repository, copy local files directly
if ($MyInvocation.MyCommand.Path) {
    $scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
    $localRepoRoot = Split-Path -Parent $scriptRoot
    if (Test-Path -LiteralPath (Join-Path $localRepoRoot "plugin.json")) {
        if (Test-Path -LiteralPath $targetDir) {
            Remove-Item -LiteralPath $targetDir -Recurse -Force
        }
        Copy-Item -LiteralPath $localRepoRoot -Destination $targetDir -Recurse -Force
        Remove-Item -LiteralPath (Join-Path $targetDir ".git") -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[Quick Snap Chat] Installed successfully to $targetDir" -ForegroundColor Green
        exit 0
    }
}

if (Get-Command agy -ErrorAction SilentlyContinue) {
    & agy plugin install "https://github.com/supercai0125/quick-snap-chat"
    exit $LASTEXITCODE
}

if (Test-Path -LiteralPath $targetDir) {
    Remove-Item -LiteralPath $targetDir -Recurse -Force
}
& git clone --depth 1 $RepoUrl $targetDir
Remove-Item -LiteralPath (Join-Path $targetDir ".git") -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "[Quick Snap Chat] Installed successfully to $targetDir" -ForegroundColor Green
