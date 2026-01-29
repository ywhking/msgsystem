# 消息系统启动脚本 (Windows PowerShell)
# 支持容器化和本地运行两种方式

[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet("Start", "Start-Local", "Stop", "Restart", "Status", "Logs", "Help")]
    [string]$Command = "Start"
)

$ErrorActionPreference = "Stop"

# 路径设置
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir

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

function Write-Step {
    param([string]$Message)
    Write-Host "[STEP] $Message" -ForegroundColor Blue
}

# 检查 Docker 是否安装
function Test-DockerInstalled {
    try {
        $null = Get-Command docker -ErrorAction Stop
        Write-Info "Docker 已安装"
        return $true
    } catch {
        Write-Error "Docker 未安装，请先安装 Docker Desktop"
        return $false
    }
}

# 检查 Docker 守护进程是否运行
function Test-DockerRunning {
    try {
        docker info | Out-Null
        Write-Info "Docker 守护进程正在运行"
        return $true
    } catch {
        Write-Error "Docker 守护进程未运行，请启动 Docker Desktop"
        return $false
    }
}

# 检查 Docker Compose
function Get-DockerComposeCommand {
    if (Get-Command docker-compose -ErrorAction SilentlyContinue) {
        Write-Info "使用 Docker Compose V1"
        return "docker-compose"
    } elseif (docker compose version -ErrorAction SilentlyContinue) {
        Write-Info "使用 Docker Compose V2"
        return "docker compose"
    } else {
        Write-Error "Docker Compose 未安装"
        return $null
    }
}

# 启动容器化服务
function Start-Containerized {
    Write-Step "启动容器化服务..."
    
    if (-not (Test-DockerInstalled)) { return }
    if (-not (Test-DockerRunning)) { return }
    
    $composeCmd = Get-DockerComposeCommand
    if (-not $composeCmd) { return }
    
    Set-Location $ProjectRoot
    
    # 检查端口占用
    $port80 = Get-NetTCPConnection -LocalPort 80 -ErrorAction SilentlyContinue
    $port443 = Get-NetTCPConnection -LocalPort 443 -ErrorAction SilentlyContinue
    
    if ($port80 -or $port443) {
        Write-Warn "端口 80 或 443 被占用，可能会启动失败"
        Write-Info "占用进程:"
        if ($port80) { $port80 | Format-Table LocalPort, OwningProcess -AutoSize }
        if ($port443) { $port443 | Format-Table LocalPort, OwningProcess -AutoSize }
    }
    
    # 启动服务
    Write-Info "启动服务 (后台模式)..."
    Invoke-Expression "$composeCmd up -d"
    
    # 等待服务就绪
    Write-Info "等待服务就绪..."
    Start-Sleep -Seconds 5
    
    # 检查服务状态
    Write-Info "服务状态:"
    Invoke-Expression "$composeCmd ps"
    
    # 显示访问信息
    Write-Step "访问信息:"
    Write-Host "  HTTPS: https://localhost" -ForegroundColor White
    Write-Host "  API 文档: https://localhost/docs" -ForegroundColor White
    Write-Host "  HTTP (重定向到 HTTPS): http://localhost" -ForegroundColor White
    Write-Host ""
    Write-Host " 查看日志: $composeCmd logs -f" -ForegroundColor Cyan
    Write-Host " 停止服务: $composeCmd down" -ForegroundColor Cyan
    Write-Host " 重启服务: $composeCmd restart" -ForegroundColor Cyan
}

# 启动本地服务
function Start-Local {
    Write-Step "启动本地服务..."
    
    Set-Location (Join-Path $ProjectRoot "msgbroker")
    
    # 检查 Python 环境
    $pythonCmd = $null
    if (Get-Command python -ErrorAction SilentlyContinue) {
        $pythonCmd = "python"
    } elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
        $pythonCmd = "python3"
    } else {
        Write-Error "Python 未安装，请先安装 Python 3.8+"
        return
    }
    
    # 检查虚拟环境
    $venvDir = "venv"
    if (-not (Test-Path $venvDir)) {
        Write-Warn "虚拟环境不存在，正在创建..."
        & $pythonCmd -m venv $venvDir
    }
    
    # 激活虚拟环境
    $activateScript = Join-Path $venvDir "Scripts\Activate.ps1"
    if (Test-Path $activateScript) {
        & $activateScript
        Write-Info "虚拟环境已激活"
    } else {
        Write-Warn "无法激活虚拟环境，使用系统 Python"
    }
    
    # 安装依赖
    Write-Info "安装依赖..."
    & pip install -r requirements.txt
    
    # 检查端口占用
    $port8000 = Get-NetTCPConnection -LocalPort 8000 -ErrorAction SilentlyContinue
    if ($port8000) {
        Write-Warn "端口 8000 被占用"
        Write-Info "占用进程:"
        $port8000 | Format-Table LocalPort, OwningProcess -AutoSize
        
        $choice = Read-Host "是否强制重启? (y/N)"
        if ($choice -eq 'y' -or $choice -eq 'Y') {
            Write-Info "停止占用端口 8000 的进程..."
            $port8000 | ForEach-Object {
                Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue
            }
            Start-Sleep -Seconds 2
        } else {
            Write-Error "端口被占用，请手动解决"
            return
        }
    }
    
    # 启动服务
    Write-Info "启动 FastAPI 服务..."
    Write-Host "按 Ctrl+C 停止服务" -ForegroundColor Yellow
    Write-Host ""
    & uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
}

# 停止容器化服务
function Stop-Containerized {
    Write-Step "停止容器化服务..."
    
    if (-not (Test-DockerInstalled)) { return }
    if (-not (Test-DockerRunning)) { return }
    
    $composeCmd = Get-DockerComposeCommand
    if (-not $composeCmd) { return }
    
    Set-Location $ProjectRoot
    Invoke-Expression "$composeCmd down"
    
    Write-Info "服务已停止"
}

# 显示状态
function Show-Status {
    Write-Step "系统状态检查..."
    
    # 检查容器服务
    $containers = docker ps --format "{{.Names}}" 2>$null
    if ($containers -contains "caddy" -or $containers -contains "msgbroker") {
        Write-Info "容器服务运行中:"
        docker ps --filter "name=caddy" --filter "name=msgbroker" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        Write-Host ""
        Write-Host "HTTPS 访问: https://localhost" -ForegroundColor White
    } else {
        Write-Warn "容器服务未运行"
    }
    
    # 检查本地服务
    $port8000 = Get-NetTCPConnection -LocalPort 8000 -ErrorAction SilentlyContinue
    if ($port8000) {
        Write-Info "本地服务运行中 (端口 8000):"
        $port8000 | Format-Table LocalPort, OwningProcess, @{Name="ProcessName";Expression={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).Name}} -AutoSize
        Write-Host ""
        Write-Host "HTTP 访问: http://localhost:8000" -ForegroundColor White
    } else {
        Write-Warn "本地服务未运行"
    }
    
    # 检查客户端模块
    Write-Info "客户端模块检查:"
    if (Test-Path (Join-Path $ProjectRoot "msgproducer\producer.py")) {
        Write-Host "  [OK] 生产者模块" -ForegroundColor Green
    } else {
        Write-Host "  [FAIL] 生产者模块" -ForegroundColor Red
    }
    
    if (Test-Path (Join-Path $ProjectRoot "msgconsumer\consumer.py")) {
        Write-Host "  [OK] 消费者模块" -ForegroundColor Green
    } else {
        Write-Host "  [FAIL] 消费者模块" -ForegroundColor Red
    }
}

# 查看日志
function Show-Logs {
    if (-not (Test-DockerInstalled)) { return }
    if (-not (Test-DockerRunning)) { return }
    
    $composeCmd = Get-DockerComposeCommand
    if (-not $composeCmd) { return }
    
    Set-Location $ProjectRoot
    Invoke-Expression "$composeCmd logs -f"
}

# 显示使用说明
function Show-Usage {
    Write-Host "消息系统管理脚本 (Windows)" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "用法: .\start.ps1 [命令]" -ForegroundColor White
    Write-Host ""
    Write-Host "命令:" -ForegroundColor Yellow
    Write-Host "  Start         启动容器化服务" -ForegroundColor White
    Write-Host "  Start-Local   启动本地服务 (非容器)" -ForegroundColor White
    Write-Host "  Stop          停止容器服务" -ForegroundColor White
    Write-Host "  Restart       重启容器服务" -ForegroundColor White
    Write-Host "  Status        查看系统状态" -ForegroundColor White
    Write-Host "  Logs          查看容器日志" -ForegroundColor White
    Write-Host "  Help          显示此帮助信息" -ForegroundColor White
    Write-Host ""
    Write-Host "示例:" -ForegroundColor Yellow
    Write-Host "  .\start.ps1 Start      启动容器化服务" -ForegroundColor White
    Write-Host "  .\start.ps1 Start-Local 启动本地服务" -ForegroundColor White
    Write-Host "  .\start.ps1 Status     查看系统状态" -ForegroundColor White
}

# 主函数
function Main {
    switch ($Command.ToLower()) {
        "start" {
            Start-Containerized
        }
        "start-local" {
            Start-Local
        }
        "stop" {
            Stop-Containerized
        }
        "restart" {
            Stop-Containerized
            Start-Sleep -Seconds 2
            Start-Containerized
        }
        "status" {
            Show-Status
        }
        "logs" {
            Show-Logs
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
}

# 运行主函数
Main