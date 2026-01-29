#!/bin/bash

# 消息系统启动脚本
# 支持容器化和本地运行两种方式

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# 检查 Docker 是否安装
check_docker() {
    if ! command -v docker &> /dev/null; then
        log_error "Docker 未安装，请先安装 Docker"
        exit 1
    fi
    
    if ! docker info &> /dev/null; then
        log_error "Docker 守护进程未运行，请启动 Docker"
        exit 1
    fi
    
    log_info "Docker 已安装并运行"
}

# 检查 Docker Compose 是否安装
check_docker_compose() {
    if ! command -v docker-compose &> /dev/null; then
        if docker compose version &> /dev/null; then
            log_info "使用 Docker Compose V2"
            DOCKER_COMPOSE_CMD="docker compose"
        else
            log_error "Docker Compose 未安装，请先安装 Docker Compose"
            exit 1
        fi
    else
        log_info "使用 Docker Compose V1"
        DOCKER_COMPOSE_CMD="docker-compose"
    fi
}

# 启动容器化服务
start_containerized() {
    log_step "启动容器化服务..."
    
    check_docker
    check_docker_compose
    
    cd "$PROJECT_ROOT"
    
    # 检查端口占用
    if lsof -i :80 &> /dev/null || lsof -i :443 &> /dev/null; then
        log_warn "端口 80 或 443 被占用，可能会启动失败"
        log_info "正在检查占用进程..."
        lsof -i :80 -i :443 | grep LISTEN || true
    fi
    
    # 启动服务
    log_info "启动服务 (后台模式)..."
    $DOCKER_COMPOSE_CMD up -d
    
    # 等待服务就绪
    log_info "等待服务就绪..."
    sleep 5
    
    # 检查服务状态
    log_info "服务状态:"
    $DOCKER_COMPOSE_CMD ps
    
    # 显示访问信息
    log_step "访问信息:"
    echo "  HTTPS: https://localhost"
    echo "  API 文档: https://localhost/docs"
    echo "  HTTP (重定向到 HTTPS): http://localhost"
    echo ""
    echo " 查看日志: $DOCKER_COMPOSE_CMD logs -f"
    echo " 停止服务: $DOCKER_COMPOSE_CMD down"
    echo " 重启服务: $DOCKER_COMPOSE_CMD restart"
}

# 启动本地服务
start_local() {
    log_step "启动本地服务..."
    
    cd "$PROJECT_ROOT/msgbroker"
    
    # 检查 Python 环境
    if ! command -v python3 &> /dev/null && ! command -v python &> /dev/null; then
        log_error "Python 未安装，请先安装 Python 3.8+"
        exit 1
    fi
    
    # 检查虚拟环境
    if [ ! -d "venv" ]; then
        log_warn "虚拟环境不存在，正在创建..."
        python3 -m venv venv || python -m venv venv
    fi
    
    # 激活虚拟环境
    if [ -f "venv/bin/activate" ]; then
        source venv/bin/activate
    elif [ -f "venv/Scripts/activate" ]; then
        source venv/Scripts/activate
    else
        log_warn "无法激活虚拟环境，使用系统 Python"
    fi
    
    # 安装依赖
    log_info "安装依赖..."
    pip install -r requirements.txt
    
    # 检查端口占用
    if lsof -i :8000 &> /dev/null; then
        log_warn "端口 8000 被占用，正在检查占用进程..."
        lsof -i :8000 | grep LISTEN || true
        read -p "是否强制重启? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            pkill -f "uvicorn.*8000" || true
            sleep 2
        else
            log_error "端口被占用，请手动解决"
            exit 1
        fi
    fi
    
    # 启动服务
    log_info "启动 FastAPI 服务..."
    echo "按 Ctrl+C 停止服务"
    echo ""
    uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
}

# 停止容器化服务
stop_containerized() {
    log_step "停止容器化服务..."
    
    check_docker
    check_docker_compose
    
    cd "$PROJECT_ROOT"
    $DOCKER_COMPOSE_CMD down
    
    log_info "服务已停止"
}

# 显示状态
show_status() {
    log_step "系统状态检查..."
    
    # 检查容器服务
    if docker ps --format "{{.Names}}" | grep -q "^caddy$\|^msgbroker$"; then
        log_info "容器服务运行中:"
        docker ps --filter "name=caddy" --filter "name=msgbroker" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        echo ""
        echo "HTTPS 访问: https://localhost"
    else
        log_warn "容器服务未运行"
    fi
    
    # 检查本地服务
    if lsof -i :8000 &> /dev/null; then
        log_info "本地服务运行中 (端口 8000):"
        lsof -i :8000 | grep LISTEN
        echo ""
        echo "HTTP 访问: http://localhost:8000"
    else
        log_warn "本地服务未运行"
    fi
    
    # 检查客户端模块
    log_info "客户端模块检查:"
    if [ -f "$PROJECT_ROOT/msgproducer/producer.py" ]; then
        echo "  [OK] 生产者模块"
    else
        echo "  [FAIL] 生产者模块"
    fi
    
    if [ -f "$PROJECT_ROOT/msgconsumer/consumer.py" ]; then
        echo "  [OK] 消费者模块"
    else
        echo "  [FAIL] 消费者模块"
    fi
}

# 显示使用说明
show_usage() {
    echo "消息系统管理脚本"
    echo ""
    echo "用法: $0 [命令]"
    echo ""
    echo "命令:"
    echo "  start         启动服务"
    echo "  start:local   启动本地服务 (非容器)"
    echo "  stop          停止容器服务"
    echo "  restart       重启容器服务"
    echo "  status        查看系统状态"
    echo "  logs          查看容器日志"
    echo "  help          显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start      启动容器化服务"
    echo "  $0 start:local 启动本地服务"
    echo "  $0 status     查看系统状态"
}

# 查看日志
show_logs() {
    check_docker
    check_docker_compose
    
    cd "$PROJECT_ROOT"
    $DOCKER_COMPOSE_CMD logs -f
}

# 主函数
main() {
    local command="${1:-start}"
    
    case "$command" in
        start)
            start_containerized
            ;;
        start:local)
            start_local
            ;;
        stop)
            stop_containerized
            ;;
        restart)
            stop_containerized
            sleep 2
            start_containerized
            ;;
        status)
            show_status
            ;;
        logs)
            show_logs
            ;;
        help|--help|-h)
            show_usage
            ;;
        *)
            log_error "未知命令: $command"
            show_usage
            exit 1
            ;;
    esac
}

# 运行主函数
main "$@"