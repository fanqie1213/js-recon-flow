[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Domain,

    [ValidateRange(1, 10)]
    [int]$Depth = 2,

    [ValidateRange(1, 1000)]
    [int]$RateLimit = 2,

    [ValidateRange(1, 100)]
    [int]$Concurrency = 1,

    [ValidateRange(1, 300)]
    [int]$Timeout = 15,

    [string]$Output,

    [string]$XnLinkFinderPath,

    [switch]$SkipInstallCheck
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

function Resolve-Tool {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [string]$ExplicitPath
    )

    if ($ExplicitPath) {
        $resolved = Resolve-Path -LiteralPath $ExplicitPath -ErrorAction SilentlyContinue
        if ($resolved) {
            return $resolved.Path
        }

        return $null
    }

    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($command) {
        return $command.Source
    }

    return $null
}

function Invoke-External {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,

        [Parameter(Mandatory = $true)]
        [string]$StepName
    )

    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$StepName 执行失败，退出码：$LASTEXITCODE"
    }
}

function Get-NonEmptyLineCount {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return 0
    }

    return @((Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue) | Where-Object { $_.Trim() }).Count
}

function Write-Summary {
    param(
        [string]$Path,
        [hashtable]$Values
    )

    $lines = @(
        "Domain: $($Values.Domain)",
        "StartedAt: $($Values.StartedAt)",
        "OutputDirectory: $($Values.OutputDirectory)",
        "Subdomains: $($Values.Subdomains)",
        "AliveHosts: $($Values.AliveHosts)",
        "Urls: $($Values.Urls)",
        "JavaScriptUrls: $($Values.JavaScriptUrls)",
        "ValidJavaScriptUrls: $($Values.ValidJavaScriptUrls)",
        "XnLinkFinderReport: $($Values.XnLinkFinderReport)",
        "Status: $($Values.Status)"
    )

    Set-Content -LiteralPath $Path -Value $lines -Encoding utf8
}

$Domain = $Domain.Trim()
if ($Domain -match '^https?://') {
    throw "Enter only the root domain, for example example.com. Do not include http:// or https://."
}

if ($Domain -match "[\\/]") {
    throw "Enter only the root domain, for example example.com. Do not include a path."
}

$repoRoot = $PSScriptRoot
if (-not $Output) {
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Output = Join-Path $repoRoot (Join-Path 'reports' (Join-Path $Domain $timestamp))
}

$outputDirectory = New-Item -ItemType Directory -Path $Output -Force
$outputPath = $outputDirectory.FullName

$subdomainsPath = Join-Path $outputPath 'subs.txt'
$alivePath = Join-Path $outputPath 'alive.txt'
$urlsPath = Join-Path $outputPath 'urls.txt'
$jsPath = Join-Path $outputPath 'js.txt'
$jsCheckPath = Join-Path $outputPath 'js_check.txt'
$jsValidPath = Join-Path $outputPath 'js_valid.txt'
$reportPath = Join-Path $outputPath 'xnlinkfinder.html'
$summaryPath = Join-Path $outputPath 'summary.txt'

$startedAt = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$summary = @{
    Domain = $Domain
    StartedAt = $startedAt
    OutputDirectory = $outputPath
    Subdomains = 0
    AliveHosts = 0
    Urls = 0
    JavaScriptUrls = 0
    ValidJavaScriptUrls = 0
    XnLinkFinderReport = ''
    Status = 'Started'
}

try {
    Write-Host '================================'
    Write-Host 'JS front-end recon automation'
    Write-Host '================================'
    Write-Status 'OK' "目标域名：$Domain"
    Write-Status 'OK' "输出目录：$outputPath"

    $subfinder = Resolve-Tool -Name 'subfinder'
    $httpx = Resolve-Tool -Name 'httpx'
    $katana = Resolve-Tool -Name 'katana'
    $xnLinkFinder = Resolve-Tool -Name 'xnLinkFinder' -ExplicitPath $XnLinkFinderPath

    if (-not $xnLinkFinder) {
        $xnLinkFinder = Resolve-Tool -Name 'xnlinkfinder'
    }

    if (-not $SkipInstallCheck) {
        $missing = @()
        foreach ($tool in @(
                @{ Name = 'subfinder'; Path = $subfinder },
                @{ Name = 'httpx'; Path = $httpx },
                @{ Name = 'katana'; Path = $katana }
            )) {
            if (-not $tool.Path) {
                $missing += $tool.Name
            }
        }

        if ($missing.Count -gt 0) {
            throw "Missing required tools: $($missing -join ', '). Run .\install.ps1 first."
        }
    }

    if (-not $subfinder -or -not $httpx -or -not $katana) {
        throw 'Missing required tools. Use .\install.ps1 first, or ensure commands are available in PATH.'
    }

    Write-Status '1/7' '正在使用 subfinder 收集子域名...'
    Invoke-External -FilePath $subfinder -Arguments @('-d', $Domain, '-silent', '-o', $subdomainsPath) -StepName 'subfinder'
    $summary.Subdomains = Get-NonEmptyLineCount -Path $subdomainsPath
    if ($summary.Subdomains -eq 0) {
        Write-Status 'WARN' 'No subdomains found; stopping.'
        $summary.Status = 'Stopped: no subdomains'
        return
    }

    Write-Status '2/7' '正在使用 httpx 探测存活站点...'
    Invoke-External -FilePath $httpx -Arguments @('-l', $subdomainsPath, '-silent', '-o', $alivePath) -StepName 'httpx alive probe'
    $summary.AliveHosts = Get-NonEmptyLineCount -Path $alivePath
    if ($summary.AliveHosts -eq 0) {
        Write-Status 'WARN' 'No alive web hosts found; stopping.'
        $summary.Status = 'Stopped: no alive hosts'
        return
    }

    Write-Status '3/7' '正在使用 katana 爬取 URL 和 JS...'
    $aliveHosts = Get-Content -LiteralPath $alivePath | Where-Object { $_.Trim() }
    $aliveHosts | & $katana -d $Depth -jc -kf all -rl $RateLimit -c $Concurrency -p 1 -timeout $Timeout -o $urlsPath
    if ($LASTEXITCODE -ne 0) {
        throw "katana 执行失败，退出码：$LASTEXITCODE"
    }
    $summary.Urls = Get-NonEmptyLineCount -Path $urlsPath

    Write-Status '4/7' '正在筛选疑似 JS 文件...'
    if (Test-Path -LiteralPath $urlsPath) {
        Get-Content -LiteralPath $urlsPath |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ -match '^https?://' -and $_ -match '\.js(?:[?#].*)?$' } |
            Sort-Object -Unique |
            Set-Content -LiteralPath $jsPath -Encoding utf8
    } else {
        Set-Content -LiteralPath $jsPath -Value @() -Encoding utf8
    }
    $summary.JavaScriptUrls = Get-NonEmptyLineCount -Path $jsPath
    if ($summary.JavaScriptUrls -eq 0) {
        Write-Status 'WARN' 'No JavaScript URLs found; skipping JS validation and xnLinkFinder.'
        $summary.Status = 'Stopped: no JavaScript URLs'
        return
    }

    Write-Status '5/7' '正在验证 JS 是否真实可访问...'
    Invoke-External -FilePath $httpx -Arguments @('-l', $jsPath, '-silent', '-status-code', '-content-type', '-o', $jsCheckPath) -StepName 'httpx JS validation'

    Write-Status '6/7' '正在生成有效 JS 列表...'
    if (Test-Path -LiteralPath $jsCheckPath) {
        Get-Content -LiteralPath $jsCheckPath |
            Where-Object { $_ -match '\[200\]' -and $_ -match 'javascript|ecmascript|text/plain|application/octet-stream' } |
            ForEach-Object { ($_ -split '\s+')[0] } |
            Sort-Object -Unique |
            Set-Content -LiteralPath $jsValidPath -Encoding utf8
    } else {
        Set-Content -LiteralPath $jsValidPath -Value @() -Encoding utf8
    }
    $summary.ValidJavaScriptUrls = Get-NonEmptyLineCount -Path $jsValidPath
    if ($summary.ValidJavaScriptUrls -eq 0) {
        Write-Status 'WARN' 'No valid accessible JavaScript URLs found; skipping xnLinkFinder.'
        $summary.Status = 'Stopped: no valid JavaScript URLs'
        return
    }

    if (-not $xnLinkFinder) {
        Write-Status 'WARN' 'xnLinkFinder command was not found; skipping JS endpoint analysis. Use -XnLinkFinderPath to specify it.'
        Write-Status 'WARN' '如未安装，请参考：pip install git+https://github.com/xnl-h4ck3r/xnLinkFinder.git'
        $summary.Status = 'Completed without xnLinkFinder'
        return
    }

    Write-Status '7/7' '正在使用 xnLinkFinder 分析 JS...'
    Invoke-External -FilePath $xnLinkFinder -Arguments @('-i', $jsValidPath, '-sf', $Domain, '-o', $reportPath) -StepName 'xnLinkFinder'
    $summary.XnLinkFinderReport = $reportPath
    $summary.Status = 'Completed'

    Write-Status 'OK' 'Completed.'
} finally {
    Write-Summary -Path $summaryPath -Values $summary
    Write-Host '================================'
    Write-Host 'Generated files:'
    Write-Host "subs.txt              子域名：$($summary.Subdomains)"
    Write-Host "alive.txt             存活站点：$($summary.AliveHosts)"
    Write-Host "urls.txt              Katana 结果：$($summary.Urls)"
    Write-Host "js.txt                疑似 JS：$($summary.JavaScriptUrls)"
    Write-Host "js_check.txt          JS 验证结果"
    Write-Host "js_valid.txt          有效 JS：$($summary.ValidJavaScriptUrls)"
    Write-Host "xnlinkfinder.html     JS 分析报告：$($summary.XnLinkFinderReport)"
    Write-Host "summary.txt           汇总：$summaryPath"
    Write-Host '================================'
}

