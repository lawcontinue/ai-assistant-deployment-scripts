#!/bin/bash
###############################################################################
# OpenClaw Docker Compose 部署方案 (推荐用于 24/7 运行)
# 适用: Mac Mini M4 16GB + 外置1TB SSD
###############################################################################

set -e

# 颜色
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

# 检测外置SSD
DETECT_EXTERNAL_SSD() {
    print_info "检测外置SSD..."
    
    # 获取所有外置卷
    EXTERNAL_VOLUMES=($(diskutil list external | grep "^/dev/disk" | head -1))
    
    if [ ${#EXTERNAL_VOLUMES[@]} -eq 0 ]; then
        print_warning "未检测到外置SSD，使用默认路径"
        STORAGE_BASE="$HOME/.openclaw"
    else
        # 列出外置卷供选择
        VOLUMES_LIST=($(ls /Volumes/ | grep -v "Macintosh HD" | grep -v "com.apple"))
        print_info "发现以下外置卷:"
        for i in "${!VOLUMES_LIST[@]}"; do
            SIZE=$(df -h "/Volumes/${VOLUMES_LIST[$i]}" 2>/dev/null | awk 'NR==2 {print $2}')
            echo "  [$((i+1))] ${VOLUMES_LIST[$i]} (${SIZE})"
        done
        
        read -p "请选择用于OpenClaw的外置卷 [1]: " selection
        selection=${selection:-1}
        
        SELECTED_VOLUME="${VOLUMES_LIST[$((selection-1))]}"
        STORAGE_BASE="/Volumes/${SELECTED_VOLUME}/openclaw-data"
        
        print_success "使用外置卷: $SELECTED_VOLUME"
    fi
    
    mkdir -p "$STORAGE_BASE"/{config,memory,logs,models}
    echo "$STORAGE_BASE" > /tmp/openclaw_storage_path
}

# 安装Docker Desktop
INSTALL_DOCKER() {
    print_info "检查Docker..."
    if command -v docker &> /dev/null; then
        print_success "Docker已安装"
        docker --version
    else
        print_info "正在安装Docker Desktop..."
        brew install --cask docker
        print_warning "请手动启动Docker Desktop应用程序"
        print_warning "安装完成后按回车继续..."
        read
    fi
}

# 创建Docker Compose配置
CREATE_DOCKER_COMPOSE() {
    STORAGE_BASE=$(cat /tmp/openclaw_storage_path)
    
    print_info "创建Docker Compose配置..."
    
    mkdir -p "$STORAGE_BASE/docker"
    cd "$STORAGE_BASE/docker"
    
    # 创建docker-compose.yml
    cat > docker-compose.yml << EOF
version: '3.8'

services:
  openclaw:
    image: openclaw/openclaw:latest
    container_name: openclaw
    restart: unless-stopped
    
    # 环境变量
    environment:
      - NODE_ENV=production
      - OPENCLAW_DATA_DIR=/app/data
      - OPENCLAW_CONFIG_DIR=/app/config
      - OPENCLAW_LOG_LEVEL=info
      # Apple Silicon 优化
      - NODE_OPTIONS=--max-old-space-size=14336
      
    # 端口映射
    ports:
      - "3000:3000"  # Web UI
      - "8080:8080"  # API Gateway
      
    # 存储卷
    volumes:
      - ${STORAGE_BASE}/config:/app/config
      - ${STORAGE_BASE}/memory:/app/memory
      - ${STORAGE_BASE}/logs:/app/logs
      - ${STORAGE_BASE}/models:/app/models
      
    # 资源限制 (M4 16GB 优化)
    deploy:
      resources:
        limits:
          memory: 12G
          cpus: '6'
        reservations:
          memory: 4G
          cpus: '2'
          
    # 健康检查
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s
      
    # 网络
    networks:
      - openclaw-network
      
    # 日志配置
    logging:
      driver: "json-file"
      options:
        max-size: "100m"
        max-file: "5"

  # 可选: 本地Ollama服务
  ollama:
    image: ollama/ollama:latest
    container_name: openclaw-ollama
    restart: unless-stopped
    volumes:
      - ${STORAGE_BASE}/models:/root/.ollama
    ports:
      - "11434:11434"
    networks:
      - openclaw-network
    deploy:
      resources:
        limits:
          memory: 8G
          cpus: '4'

networks:
  openclaw-network:
    driver: bridge
EOF
    
    print_success "Docker Compose配置已创建"
}

# 创建环境变量文件
CREATE_ENV_FILE() {
    STORAGE_BASE=$(cat /tmp/openclaw_storage_path)
    
    cat > "$STORAGE_BASE/docker/.env" << 'EOF'
# OpenClaw Docker 环境配置
# Mac Mini M4 专用

# 基础配置
OPENCLAW_AGENT_NAME=Moltbot
OPENCLAW_DEFAULT_MODEL=claude-3-5-sonnet-20241022

# 内存配置 (16GB RAM)
NODE_OPTIONS=--max-old-space-space-size=14336

# API密钥 (请填入您的密钥)
# ANTHROPIC_API_KEY=your_key_here
# OPENAI_API_KEY=your_key_here
# GROQ_API_KEY=your_key_here

# 本地Ollama配置
OLLAMA_HOST=http://ollama:11434
OLLAMA_MODEL=llama3.2

# 安全设置
SANDBOX_ENABLED=true
APPROVAL_REQUIRED=true
EOF

    print_success "环境配置文件已创建: $STORAGE_BASE/docker/.env"
    print_warning "请编辑 .env 文件填入您的API密钥"
}

# 创建管理脚本
CREATE_MANAGEMENT_SCRIPTS() {
    STORAGE_BASE=$(cat /tmp/openclaw_storage_path)
    
    # 主管理脚本
    cat > "$STORAGE_BASE/docker/openclaw-docker.sh" << 'EOF'
#!/bin/bash
# OpenClaw Docker 管理脚本

COMPOSE_FILE="$(dirname "$0")/docker-compose.yml"
ENV_FILE="$(dirname "$0")/.env"

case "$1" in
    start)
        echo "🚀 启动 OpenClaw Docker 服务..."
        docker-compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d
        echo "✅ 服务已启动"
        echo "📱 Web界面: http://localhost:3000"
        echo "🔌 API地址: http://localhost:8080"
        ;;
        
    stop)
        echo "🛑 停止 OpenClaw Docker 服务..."
        docker-compose -f "$COMPOSE_FILE" down
        echo "✅ 服务已停止"
        ;;
        
    restart)
        echo "🔄 重启 OpenClaw Docker 服务..."
        docker-compose -f "$COMPOSE_FILE" restart
        echo "✅ 服务已重启"
        ;;
        
    status)
        echo "📊 服务状态:"
        docker-compose -f "$COMPOSE_FILE" ps
        ;;
        
    logs)
        echo "📜 查看日志 (按 Ctrl+C 退出)..."
        docker-compose -f "$COMPOSE_FILE" logs -f
        ;;
        
    update)
        echo "⬆️  更新 OpenClaw 镜像..."
        docker-compose -f "$COMPOSE_FILE" pull
        docker-compose -f "$COMPOSE_FILE" up -d
        echo "✅ 更新完成"
        ;;
        
    backup)
        BACKUP_DIR="$(dirname "$0")/../backups"
        mkdir -p "$BACKUP_DIR"
        BACKUP_FILE="$BACKUP_DIR/openclaw-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
        
        echo "💾 创建备份..."
        docker-compose -f "$COMPOSE_FILE" stop
        tar -czf "$BACKUP_FILE" -C "$(dirname "$0")/.." config memory
        docker-compose -f "$COMPOSE_FILE" start
        
        echo "✅ 备份完成: $BACKUP_FILE"
        ;;
        
    shell)
        echo "🐚 进入 OpenClaw 容器..."
        docker-compose -f "$COMPOSE_FILE" exec openclaw /bin/sh
        ;;
        
    *)
        echo "OpenClaw Docker 管理脚本"
        echo ""
        echo "用法: $0 {start|stop|restart|status|logs|update|backup|shell}"
        echo ""
        echo "命令:"
        echo "  start    - 启动服务"
        echo "  stop     - 停止服务"
        echo "  restart  - 重启服务"
        echo "  status   - 查看服务状态"
        echo "  logs     - 查看实时日志"
        echo "  update   - 更新镜像"
        echo "  backup   - 备份数据"
        echo "  shell    - 进入容器shell"
        exit 1
        ;;
esac
EOF

    chmod +x "$STORAGE_BASE/docker/openclaw-docker.sh"
    
    # 创建启动代理plist（Docker版）
    cat > "$HOME/Library/LaunchAgents/com.openclaw.docker.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.openclaw.docker</string>
    <key>ProgramArguments</key>
    <array>
        <string>${STORAGE_BASE}/docker/openclaw-docker.sh</string>
        <string>start</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>WorkingDirectory</key>
    <string>${STORAGE_BASE}/docker</string>
</dict>
</plist>
EOF

    print_success "管理脚本已创建"
}

# 主流程
main() {
    echo "═══════════════════════════════════════════════════════════════"
    echo "   OpenClaw Docker Compose 部署方案"
    echo "   专为 Mac Mini M4 + 外置SSD 优化"
    echo "═══════════════════════════════════════════════════════════════"
    
    DETECT_EXTERNAL_SSD
    INSTALL_DOCKER
    CREATE_DOCKER_COMPOSE
    CREATE_ENV_FILE
    CREATE_MANAGEMENT_SCRIPTS
    
    STORAGE_BASE=$(cat /tmp/openclaw_storage_path)
    
    echo ""
    echo "✅ Docker Compose 配置完成！"
    echo ""
    echo "📂 配置位置: $STORAGE_BASE/docker/"
    echo ""
    echo "🚀 下一步操作:"
    echo "   1. 编辑配置文件: $STORAGE_BASE/docker/.env"
    echo "   2. 填入您的 API 密钥"
    echo "   3. 启动服务: $STORAGE_BASE/docker/openclaw-docker.sh start"
    echo ""
    echo "⚙️  常用命令:"
    echo "   • 启动: $STORAGE_BASE/docker/openclaw-docker.sh start"
    echo "   • 停止: $STORAGE_BASE/docker/openclaw-docker.sh stop"
    echo "   • 日志: $STORAGE_BASE/docker/openclaw-docker.sh logs"
    echo ""
}

main
