$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$mainScript = Join-Path $repoRoot 'js-recon.ps1'
$installScript = Join-Path $repoRoot 'install.ps1'
$readme = Join-Path $repoRoot 'README.md'
$gitignore = Join-Path $repoRoot '.gitignore'

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Assert-Contains {
    param(
        [string]$Text,
        [string]$Pattern,
        [string]$Message
    )

    Assert-True -Condition ($Text -match $Pattern) -Message $Message
}

Write-Host '[TEST] Project files exist'
Assert-True -Condition (Test-Path -LiteralPath $mainScript) -Message 'js-recon.ps1 should exist.'
Assert-True -Condition (Test-Path -LiteralPath $installScript) -Message 'install.ps1 should exist.'
Assert-True -Condition (Test-Path -LiteralPath $readme) -Message 'README.md should exist.'
Assert-True -Condition (Test-Path -LiteralPath $gitignore) -Message '.gitignore should exist.'

$mainContent = Get-Content -LiteralPath $mainScript -Raw
$installContent = Get-Content -LiteralPath $installScript -Raw
$readmeContent = Get-Content -LiteralPath $readme -Raw
$gitignoreContent = Get-Content -LiteralPath $gitignore -Raw

Write-Host '[TEST] js-recon.ps1 exposes expected CLI parameters'
foreach ($parameter in 'Domain', 'Depth', 'RateLimit', 'Concurrency', 'Timeout', 'Output', 'XnLinkFinderPath', 'SkipInstallCheck') {
    Assert-Contains -Text $mainContent -Pattern ([regex]::Escape('$' + $parameter)) -Message "js-recon.ps1 should define -$parameter."
}

Write-Host '[TEST] js-recon.ps1 validates domain and produces report outputs'
Assert-Contains -Text $mainContent -Pattern 'https\?://' -Message 'js-recon.ps1 should reject domains with protocol prefixes.'
Assert-Contains -Text $mainContent -Pattern 'reports' -Message 'js-recon.ps1 should default output under reports.'
Assert-Contains -Text $mainContent -Pattern 'summary\.txt' -Message 'js-recon.ps1 should generate summary.txt.'
Assert-Contains -Text $mainContent -Pattern 'xnlinkfinder\.html' -Message 'js-recon.ps1 should generate xnlinkfinder.html.'

Write-Host '[TEST] js-recon.ps1 does not contain mojibake text'
Assert-True -Condition ($mainContent -notmatch '鍔|淇|绋|鐢|璺|銆|锛|渚|瀹|鏍|鍚|娲|鎵|姝|妫|鏀|畾|涓') -Message 'js-recon.ps1 should not contain mojibake Chinese text.'
Assert-Contains -Text $mainContent -Pattern '正在使用 subfinder 收集子域名' -Message 'js-recon.ps1 should contain readable Chinese status text.'
Assert-Contains -Text $mainContent -Pattern '目标域名' -Message 'js-recon.ps1 should contain readable target-domain text.'

Write-Host '[TEST] js-recon.ps1 orchestrates expected tools'
foreach ($tool in 'subfinder', 'httpx', 'katana', 'xnLinkFinder') {
    Assert-Contains -Text $mainContent -Pattern $tool -Message "js-recon.ps1 should reference $tool."
}
Assert-Contains -Text $mainContent -Pattern '\.js\(\?:\[\?#\]' -Message 'js-recon.ps1 should filter JavaScript URLs.'
Assert-Contains -Text $mainContent -Pattern 'javascript\|ecmascript\|text/plain\|application/octet-stream' -Message 'js-recon.ps1 should validate JS content types.'

Write-Host '[TEST] install.ps1 installs Go-based tools and diagnoses xnLinkFinder'
Assert-Contains -Text $installContent -Pattern 'go install' -Message 'install.ps1 should use go install.'
foreach ($module in 'subfinder/v2/cmd/subfinder', 'httpx/cmd/httpx', 'katana/cmd/katana') {
    Assert-Contains -Text $installContent -Pattern ([regex]::Escape($module)) -Message "install.ps1 should install $module."
}
Assert-Contains -Text $installContent -Pattern 'pip install git\+https://github\.com/xnl-h4ck3r/xnLinkFinder\.git' -Message 'install.ps1 should show xnLinkFinder install command.'

Write-Host '[TEST] docs and ignores cover project usage'
foreach ($pattern in '鎺堟潈', 'install\.ps1', 'js-recon\.ps1', 'reports/<domain>') {
    Assert-Contains -Text $readmeContent -Pattern $pattern -Message "README.md should mention $pattern."
}
foreach ($pattern in 'reports/', '\*.html', 'subs\.txt', 'alive\.txt', 'urls\.txt', 'js_check\.txt') {
    Assert-Contains -Text $gitignoreContent -Pattern $pattern -Message ".gitignore should ignore $pattern."
}

Write-Host '[PASS] All static project tests passed.'


