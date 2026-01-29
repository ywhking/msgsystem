# Windows 证书管理脚本
# 用于导出和信任 Caddy 生成的自签名证书

[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet("Export", "Generate", "Trust", "All", "Help")]
    [string]$Command = "Export"
)

$ErrorActionPreference = "Stop"

# 路径设置
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir
$CaddyDataDir = Join-Path $ProjectRoot "caddy\data"
$CertDir = Join-Path $ProjectRoot "certs"
$ExportDir = Join-Path $CertDir "export"

# 颜色输出函数
function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# 检查 Docker 是否运行
function Test-DockerRunning {
    try {
        docker info | Out-Null
        Write-Info "Docker 正在运行"
        return $true
    } catch {
        Write-Error "Docker 没有运行，请启动 Docker Desktop"
        return $false
    }
}

# 检查 Caddy 容器是否运行
function Test-CaddyContainer {
    try {
        $containers = docker ps --format "{{.Names}}"
        if ($containers -contains "caddy") {
            Write-Info "Caddy 容器正在运行"
            return $true
        } else {
            Write-Warn "Caddy 容器没有运行，请先启动服务: docker-compose up -d"
            return $false
        }
    } catch {
        Write-Warn "检查容器时出错: $_"
        return $false
    }
}

# 导出证书
function Export-Certificate {
    Write-Info "正在导出证书..."
    
    # 创建证书目录
    New-Item -ItemType Directory -Path $ExportDir -Force | Out-Null
    
    # 从 Caddy 容器导出证书
    if (Test-CaddyContainer) {
        try {
            # 尝试从容器中获取证书
            docker exec caddy cat /data/caddy/pki/authorities/local/root.crt | Out-File -FilePath (Join-Path $ExportDir "root.crt") -Encoding ASCII
            Write-Info "证书已导出到: $(Join-Path $ExportDir "root.crt")"
            
            # 复制为 PEM 格式
            Copy-Item (Join-Path $ExportDir "root.crt") (Join-Path $ExportDir "root.pem")
            
            Write-Info "证书文件:"
            Get-ChildItem $ExportDir | Format-Table Name, Length, LastWriteTime
        } catch {
            Write-Warn "无法从容器获取证书: $_"
            Write-Warn "使用本地生成的证书"
            Generate-LocalCertificate
        }
    } else {
        Write-Warn "Caddy 容器未运行，使用本地生成的证书"
        Generate-LocalCertificate
    }
}

# 生成本地证书
function Generate-LocalCertificate {
    Write-Info "生成本地自签名证书..."
    
    New-Item -ItemType Directory -Path $CertDir -Force | Out-Null
    
    # 检查是否安装了 OpenSSL
    $opensslPath = Get-Command openssl -ErrorAction SilentlyContinue
    if (-not $opensslPath) {
        Write-Error "OpenSSL 未安装。请从 https://slproweb.com/products/Win32OpenSSL.html 安装"
        Write-Info "或者使用 Chocolatey 安装: choco install openssl"
        return
    }
    
    # 生成私钥和证书
    $keyPath = Join-Path $CertDir "localhost.key"
    $crtPath = Join-Path $CertDir "localhost.crt"
    
    openssl req -x509 `
        -newkey rsa:4096 `
        -keyout $keyPath `
        -out $crtPath `
        -days 3650 `
        -nodes `
        -subj "/C=CN/ST=Beijing/L=Beijing/O=Message Broker/CN=localhost" `
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    
    if (Test-Path $crtPath) {
        # 复制到导出目录
        Copy-Item $crtPath (Join-Path $ExportDir "root.crt")
        Copy-Item $keyPath (Join-Path $ExportDir "root.key")
        
        Write-Info "本地证书已生成到: $CertDir"
        Write-Info "导出证书在: $ExportDir"
    } else {
        Write-Error "证书生成失败"
    }
}

# 信任证书 (Windows)
function Trust-CertificateWindows {
    Write-Info "在 Windows 上信任证书..."
    
    $certPath = Join-Path $ExportDir "root.crt"
    if (-not (Test-Path $certPath)) {
        Write-Error "证书文件不存在: $certPath"
        Write-Info "请先运行: .\export-certificate.ps1 Export"
        return
    }
    
    # 导入证书到当前用户的受信任根证书存储
    try {
        $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($certPath)
        $store = New-Object System.Security.Cryptography.X509Certificates.X509Store(
            [System.Security.Cryptography.X509Certificates.StoreName]::Root,
            [System.Security.Cryptography.X509Certificates.StoreLocation]::CurrentUser
        )
        $store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
        $store.Add($cert)
        $store.Close()
        
        Write-Info "证书已添加到当前用户的受信任根证书存储"
        
        # 也可选添加到本地计算机存储 (需要管理员权限)
        if ($IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            $machineStore = New-Object System.Security.Cryptography.X509Certificates.X509Store(
                [System.Security.Cryptography.X509Certificates.StoreName]::Root,
                [System.Security.Cryptography.X509Certificates.StoreLocation]::LocalMachine
            )
            $machineStore.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
            $machineStore.Add($cert)
            $machineStore.Close()
            Write-Info "证书已添加到本地计算机的受信任根证书存储"
        } else {
            Write-Warn "要以管理员身份添加到本地计算机存储，请使用:"
            Write-Host "    Start-Process PowerShell -Verb RunAs -ArgumentList '-File', '$(Join-Path $ScriptDir "export-certificate.ps1")', 'Trust'" -ForegroundColor Cyan
        }
    } catch {
        Write-Error "信任证书时出错: $_"
    }
}

# 显示使用说明
function Show-Usage {
    Write-Host "Windows 证书管理脚本" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "用法: .\export-certificate.ps1 [命令]" -ForegroundColor White
    Write-Host ""
    Write-Host "命令:" -ForegroundColor Yellow
    Write-Host "  Export     导出证书 (默认)" -ForegroundColor White
    Write-Host "  Generate   生成本地证书" -ForegroundColor White
    Write-Host "  Trust      信任证书 (Windows)" -ForegroundColor White
    Write-Host "  All        导出并信任证书" -ForegroundColor White
    Write-Host "  Help       显示此帮助信息" -ForegroundColor White
    Write-Host ""
    Write-Host "示例:" -ForegroundColor Yellow
    Write-Host "  .\export-certificate.ps1 Export" -ForegroundColor White
    Write-Host "  .\export-certificate.ps1 Trust" -ForegroundColor White
    Write-Host "  .\export-certificate.ps1 All" -ForegroundColor White
    Write-Host ""
    Write-Host "注意:" -ForegroundColor Yellow
    Write-Host "  - 信任证书可能需要管理员权限" -ForegroundColor White
    Write-Host "  - 本地证书生成需要安装 OpenSSL" -ForegroundColor White
}

# 主函数
function Main {
    switch ($Command.ToLower()) {
        "export" {
            if (Test-DockerRunning) {
                Export-Certificate
            }
        }
        "generate" {
            Generate-LocalCertificate
        }
        "trust" {
            Export-Certificate
            Trust-CertificateWindows
        }
        "all" {
            if (Test-DockerRunning) {
                Export-Certificate
                Trust-CertificateWindows
            }
        }
        "help" {
            Show-Usage
        }
        default {
            Write-Error "未知命令: $Command"
            Show-Usage
            exit 1
        }
    }
    
    Write-Info "完成!"
}

# 运行主函数
Main