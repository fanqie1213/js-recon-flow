# JS Recon 自动化工具


这是一个用于授权目标的 JS 前端信息收集辅助工具，自动串联 `subfinder`、`httpx`、`katana` 和 `xnLinkFinder`，帮助整理子域、存活站点、URL、JavaScript 文件和 JS 接口分析结果。

> 仅用于你拥有或已获得明确授权的目标。请控制速率和并发，避免影响目标业务。

## 功能流程

```text
subfinder -> httpx -> katana -> JS 过滤 -> JS 可访问性验证 -> xnLinkFinder 分析
```

每次扫描都会输出到独立目录：`reports/<domain>/<timestamp>/`。

## 依赖

必需工具：

- Go：用于安装 ProjectDiscovery 工具。
- Python/pip：用于安装或运行 `xnLinkFinder`。
- `subfinder`：子域名收集。
- `httpx`：存活探测和 JS 可访问性验证。
- `katana`：URL 和 JS 爬取。
- `xnLinkFinder`：JS 内接口和链接分析。

Windows 可参考安装运行时：

```powershell
winget install GoLang.Go
winget install Python.Python.3.12
```

## 快速开始

先检测并安装/更新 Go 生态工具：

```powershell
.\install.ps1
```

如果要强制更新 `subfinder`、`httpx`、`katana`：

```powershell
.\install.ps1 -Update
```

运行扫描：

```powershell
.\js-recon.ps1 -Domain example.com
```

自定义 katana 参数：

```powershell
.\js-recon.ps1 -Domain example.com -Depth 2 -RateLimit 2 -Concurrency 1 -Timeout 15
```

自定义输出目录：

```powershell
.\js-recon.ps1 -Domain example.com -Output .\reports\example.com
```

如果 `xnLinkFinder` 已安装但没有加入 PATH，可指定路径：

```powershell
.\js-recon.ps1 -Domain example.com -XnLinkFinderPath "C:\path\to\xnLinkFinder.exe"
```

跳过启动前依赖检测：

```powershell
.\js-recon.ps1 -Domain example.com -SkipInstallCheck
```

## xnLinkFinder 排查

如果 `install.ps1` 提示没有找到 `xnLinkFinder`，可尝试：

```powershell
pip install git+https://github.com/xnl-h4ck3r/xnLinkFinder.git
```

如果你已经通过 pip 安装，但脚本仍找不到命令，通常是 Python Scripts 目录未加入 PATH。可用下面命令寻找常见位置：

```powershell
Get-ChildItem "$env:USERPROFILE\AppData\Roaming\Python" -Recurse -Filter "xnLinkFinder*"
Get-ChildItem "$env:LOCALAPPDATA\Programs\Python" -Recurse -Filter "xnLinkFinder*"
```

找到后可用 `-XnLinkFinderPath` 指定完整路径。

## 输出说明

默认输出目录格式：`reports/<domain>/<yyyyMMdd-HHmmss>/`。

主要文件：

- `subs.txt`：`subfinder` 收集到的子域名。
- `alive.txt`：`httpx` 探测到的存活 Web 站点。
- `urls.txt`：`katana` 爬取结果。
- `js.txt`：从 URL 中筛选出的疑似 JS 文件。
- `js_check.txt`：JS 文件的状态码和内容类型验证结果。
- `js_valid.txt`：状态码为 `200` 且内容类型符合规则的有效 JS。
- `xnlinkfinder.html`：`xnLinkFinder` 生成的 HTML 报告。
- `summary.txt`：本次扫描的数量汇总和状态。

## 参数

`js-recon.ps1` 支持：

- `-Domain`：必填，只输入根域名，例如 `example.com`，不要包含 `http://`、`https://` 或路径。
- `-Depth`：katana 爬取深度，默认 `2`。
- `-RateLimit`：katana 速率限制，默认 `2`。
- `-Concurrency`：katana 并发数，默认 `1`。
- `-Timeout`：katana 超时秒数，默认 `15`。
- `-Output`：自定义输出目录。
- `-XnLinkFinderPath`：指定未加入 PATH 的 `xnLinkFinder` 路径。
- `-SkipInstallCheck`：跳过依赖检测。


## 合规提醒

本项目用于信息安全学习、授权测试和个人自动化工具开发。请仅在获得授权的范围内使用，不要对未授权目标进行扫描、爬取或接口分析。
