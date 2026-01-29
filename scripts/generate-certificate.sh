#!/bin/bash

# 证书管理脚本
# 用于导出和信任 Caddy 生成的自签名证书

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
CADDY_DATA_DIR="$PROJECT_ROOT/caddy/data"
CERT_DIR="$PROJECT_ROOT/certs"
EXPORT_DIR="$CERT_DIR/export"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

# 检查 Docker 是否运行
check_docker() {
    if ! docker info > /dev/null 2>&1; then
        log_error "Docker 没有运行，请启动 Docker 服务"
        exit 1
    fi
    log_info "Docker 正在运行"
}

# 检查 Caddy 容器是否运行
check_caddy_container() {
    if ! docker ps --format "{{.Names}}" | grep -q "^caddy$"; then
        log_warn "Caddy 容器没有运行，请先启动服务: docker-compose up -d"
        return 1
    fi
    log_info "Caddy 容器正在运行"
    return 0
}

# 导出证书
export_certificate() {
    log_info "正在导出证书..."
    
    # 创建证书目录
    mkdir -p "$EXPORT_DIR"
    
    # 从 Caddy 容器导出证书
    if check_caddy_container; then
        # 尝试从容器中获取证书
        if docker exec caddy cat /data/caddy/pki/authorities/local/root.crt > "$EXPORT_DIR/root.crt" 2>/dev/null; then
            log_info "证书已导出到: $EXPORT_DIR/root.crt"
            
            # 转换为 PEM 格式
            cp "$EXPORT_DIR/root.crt" "$EXPORT_DIR/root.pem"
            
            # 生成公钥
            openssl x509 -in "$EXPORT_DIR/root.crt" -pubkey -noout > "$EXPORT_DIR/public.pem" 2>/dev/null || true
            
            log_info "证书文件:"
            ls -la "$EXPORT_DIR/"
        else
            log_warn "无法从容器获取证书，使用本地生成的证书"
            generate_local_certificate
        fi
    else
        log_warn "Caddy 容器未运行，使用本地生成的证书"
        generate_local_certificate
    fi
}

# 生成本地证书
generate_local_certificate() {
    log_info "生成本地自签名证书..."
    
    mkdir -p "$CERT_DIR"
    
    # 生成私钥和证书
    openssl req -x509 \
        -newkey rsa:4096 \
        -keyout "$CERT_DIR/localhost.key" \
        -out "$CERT_DIR/localhost.crt" \
        -days 3650 \
        -nodes \
        -subj "/C=CN/ST=Beijing/L=Beijing/O=Message Broker/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    
    # 复制到导出目录
    cp "$CERT_DIR/localhost.crt" "$EXPORT_DIR/root.crt"
    cp "$CERT_DIR/localhost.key" "$EXPORT_DIR/root.key"
    
    log_info "本地证书已生成到: $CERT_DIR/"
    log_info "导出证书在: $EXPORT_DIR/"
}

# 信任证书 (macOS)
trust_certificate_macos() {
    if [[ "$OSTYPE" != "darwin"* ]]; then
        return
    fi
    
    log_info "在 macOS 上信任证书..."
    
    if [[ -f "$EXPORT_DIR/root.crt" ]]; then
        # 将证书添加到系统钥匙串
        sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain "$EXPORT_DIR/root.crt"
        log_info "证书已添加到 macOS 系统钥匙串"
    else
        log_error "证书文件不存在: $EXPORT_DIR/root.crt"
    fi
}

# 信任证书 (Linux)
trust_certificate_linux() {
    if [[ "$OSTYPE" != "linux"* ]]; then
        return
    fi
    
    log_info "在 Linux 上信任证书..."
    
    # 检测发行版
    if [[ -f /etc/debian_version ]]; then
        # Debian/Ubuntu
        sudo cp "$EXPORT_DIR/root.crt" /usr/local/share/ca-certificates/localhost.crt
        sudo update-ca-certificates
        log_info "证书已添加到 Debian/Ubuntu CA 存储"
    elif [[ -f /etc/redhat-release ]]; then
        # RHEL/CentOS/Fedora
        sudo cp "$EXPORT_DIR/root.crt" /etc/pki/ca-trust/source/anchors/
        sudo update-ca-trust
        log_info "证书已添加到 RHEL/CentOS/Fedora CA 存储"
    else
        log_warn "不支持的 Linux 发行版，请手动信任证书"
    fi
}

# 显示使用说明
show_usage() {
    echo "证书管理脚本"
    echo ""
    echo "用法: $0 [命令]"
    echo ""
    echo "命令:"
    echo "  export     导出证书 (默认)"
    echo "  generate   生成本地证书"
    echo "  trust      信任证书 (根据系统)"
    echo "  all        导出并信任证书"
    echo "  help       显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 export"
    echo "  $0 trust"
    echo "  $0 all"
}

# 主函数
main() {
    local command="${1:-export}"
    
    case "$command" in
        export)
            check_docker
            export_certificate
            ;;
        generate)
            generate_local_certificate
            ;;
        trust)
            export_certificate
            trust_certificate_macos
            trust_certificate_linux
            ;;
        all)
            check_docker
            export_certificate
            trust_certificate_macos
            trust_certificate_linux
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
    
    log_info "完成!"
}

# 运行主函数
main "$@"