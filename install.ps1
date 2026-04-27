[CmdletBinding()]
param(
    [switch]$Update,

    [string]$XnLinkFinderPath
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Write-Status {
    param(
        [string]$Level,
        [string]$Message
    )

    Write-Host "[$Level] $Message"
}

function Test-CommandExists {
    param([string]$Name)

    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Resolve-OptionalPath {
    param([string]$Path)

    if (-not $Path) {
        return $null
    }

    $resolved = Resolve-Path -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($resolved) {
        return $resolved.Path
    }

    return $null
}

function Install-GoTool {
    param(
        [string]$Name,
        [string]$Package
    )

    if ((Test-CommandExists -Name $Name) -and -not $Update) {
        $source = (Get-Command $Name).Source
        Write-Status 'OK' "$Name exists: $source"
        return
    }

    if (-not (Test-CommandExists -Name 'go')) {
        Write-Status 'ERROR' 'Go was not found. Install Go and make sure go is in PATH.'
        Write-Host 'Windows example: winget install GoLang.Go'
        throw 'Go runtime is missing.'
    }

    $action = if ($Update) { 'Updating' } else { 'Installing' }
    Write-Status 'INFO' "$action ${Name}: go install $Package@latest"
    & go install "$Package@latest"
    if ($LASTEXITCODE -ne 0) {
        throw "$Name install failed with exit code: $LASTEXITCODE"
    }

    if (Test-CommandExists -Name $Name) {
        Write-Status 'OK' "$Name is available: $((Get-Command $Name).Source)"
        return
    }

    $goPath = & go env GOPATH
    Write-Status 'WARN' "$Name was installed or updated, but the command is still not visible in PATH."
    Write-Status 'WARN' "Add GOPATH bin to PATH if needed: $goPath\bin"
}

function Test-XnLinkFinder {
    param([string]$ExplicitPath)

    $resolvedExplicitPath = Resolve-OptionalPath -Path $ExplicitPath
    if ($resolvedExplicitPath) {
        Write-Status 'OK' "Custom xnLinkFinder path is available: $resolvedExplicitPath"
        return $true
    }

    foreach ($name in @('xnLinkFinder', 'xnlinkfinder', 'xnLinkFinder.py')) {
        $command = Get-Command $name -ErrorAction SilentlyContinue
        if ($command) {
            Write-Status 'OK' "xnLinkFinder command is available: $($command.Source)"
            return $true
        }
    }

    Write-Status 'WARN' 'xnLinkFinder was not found in PATH.'

    $pythonCommands = @('python', 'python3', 'py') | Where-Object { Test-CommandExists -Name $_ }
    $pipCommands = @('pip', 'pip3') | Where-Object { Test-CommandExists -Name $_ }

    if ($pythonCommands.Count -eq 0) {
        Write-Status 'WARN' 'python/python3/py was not found. If Python is installed, check PATH.'
        Write-Host 'Windows example: winget install Python.Python.3.12'
    } else {
        Write-Status 'OK' "Python launcher found: $($pythonCommands -join ', ')"
    }

    if ($pipCommands.Count -eq 0) {
        Write-Status 'WARN' 'pip/pip3 was not found. If pip is installed, check PATH.'
    } else {
        Write-Status 'OK' "pip found: $($pipCommands -join ', ')"
    }

    Write-Host 'Install xnLinkFinder with:'
    Write-Host 'pip install git+https://github.com/xnl-h4ck3r/xnLinkFinder.git'
    Write-Host 'If it is installed but not visible, add the Python Scripts directory to PATH or use -XnLinkFinderPath with js-recon.ps1.'
    return $false
}

Write-Host '================================'
Write-Host 'JS Recon dependency check/install'
Write-Host '================================'

Install-GoTool -Name 'subfinder' -Package 'github.com/projectdiscovery/subfinder/v2/cmd/subfinder'
Install-GoTool -Name 'httpx' -Package 'github.com/projectdiscovery/httpx/cmd/httpx'
Install-GoTool -Name 'katana' -Package 'github.com/projectdiscovery/katana/cmd/katana'
[void](Test-XnLinkFinder -ExplicitPath $XnLinkFinderPath)

Write-Host '================================'
Write-Status 'OK' 'Dependency check/install flow finished.'
Write-Host '================================'

