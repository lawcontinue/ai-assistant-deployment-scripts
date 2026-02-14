#!/bin/bash
###############################################################################
# n8n AI Starter Kit - Mac Mini M4 一键部署脚本
# 适用配置: Mac Mini M4, 16GB RAM, 256GB内置 + 1TB外置SSD
# 功能: 工作流自动化 + AI + 本地LLM + 向量数据库
# 版本: 1.0.0
###############################################################################

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# 打印函数
print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_step() { echo -e "${CYAN}[STEP $1]${NC} $2"; }

# 检查系统
check_system() {
    print_step "1" "检查系统环境..."
    
    # 检查macOS版本
    OS_VERSION=$(sw_vers -productVersion)
    print_info "macOS版本: $OS_VERSION"
    
    # 检查架构
    ARCH=$(uname -m)
    if [ "$ARCH" != "arm64" ]; then
        print_warning "当前不是Apple Silicon架构，性能可能受限"
    else
        print_success "检测到Apple Silicon (M4)"
    fi
    
    # 检查内存
    RAM_GB=$(system_profiler SPHardwareDataType | grep "Memory:" | awk '{print $2}')
    print_info "内存容量: ${RAM_GB}GB"
    
    if [ "$RAM_GB" -lt 8 ]; then
        print_error "内存不足8GB，建议至少16GB"
        exit 1
    fi
    
    # 检查Docker
    if ! command -v docker &> /dev/null; then
        print_warning "Docker未安装，将自动安装"
        INSTALL_DOCKER=true
    else
        print_success "Docker已安装: $(docker --version)"
        INSTALL_DOCKER=false
    fi
    
    # 检查Homebrew
    if ! command -v brew &> /dev/null; then
        print_warning "Homebrew未安装，将自动安装"
        INSTALL_BREW=true
    else
        print_success "Homebrew已安装"
        INSTALL_BREW=false
    fi
}

# 安装Homebrew
install_homebrew() {
    if [ "$INSTALL_BREW" = true ]; then
        print_step "2" "安装Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        if [[ $(uname -m) == "arm64" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
        print_success "Homebrew安装完成"
    fi
}

# 安装Docker Desktop
install_docker() {
    if [ "$INSTALL_DOCKER" = true ]; then
        print_step "3" "安装Docker Desktop..."
        brew install --cask docker
        
        print_warning "请手动启动Docker Desktop应用程序"
        print_warning "Docker Desktop启动后按回车继续..."
        read
        
        # 等待Docker就绪
        print_info "等待Docker服务启动..."
        while ! docker info &> /dev/null; do
            sleep 2
        done
        print_success "Docker服务已就绪"
    fi
}

# 配置外置SSD存储
setup_storage() {
    print_step "4" "配置外置SSD存储..."
    
    # 检测外置卷
    EXTERNAL_VOLUMES=($(ls /Volumes/ | grep -v "Macintosh HD" | grep -v "com.apple"))
    
    if [ ${#EXTERNAL_VOLUMES[@]} -eq 0 ]; then
        print_warning "未检测到外置SSD，使用默认路径 ~/.n8n"
        STORAGE_BASE="$HOME/.n8n"
    else
        print_info "发现外置卷:"
        for i in "${!EXTERNAL_VOLUMES[@]}"; do
            SIZE=$(df -h "/Volumes/${EXTERNAL_VOLUMES[$i]}" 2>/dev/null | awk 'NR==2 {print $2}')
            echo "  [$((i+1))] ${EXTERNAL_VOLUMES[$i]} (${SIZE})"
        done
        
        read -p "请选择用于n8n的外置卷编号 [1]: " selection
        selection=${selection:-1}
        
        if [ "$selection" -le "${#EXTERNAL_VOLUMES[@]}" ]; then
            SELECTED_VOLUME="${EXTERNAL_VOLUMES[$((selection-1))]}"
            STORAGE_BASE="/Volumes/${SELECTED_VOLUME}/n8n-data"
            print_success "使用外置卷: $SELECTED_VOLUME"
        else
            STORAGE_BASE="$HOME/.n8n"
            print_warning "无效选择，使用默认路径"
        fi
    fi
    
    # 创建目录结构
    mkdir -p "$STORAGE_BASE"/{n8n,postgres,qdrant,ollama,backups}
    
    # 设置权限
    chmod 755 "$STORAGE_BASE"
    
    # 保存路径
    echo "$STORAGE_BASE" > /tmp/n8n_storage_path
    
    print_success "存储配置完成: $STORAGE_BASE"
}

# 创建Docker Compose配置
create_docker_compose() {
    print_step "5" "创建Docker Compose配置..."
    
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    mkdir -p "$STORAGE_BASE/docker"
    cd "$STORAGE_BASE/docker"
    
    # 创建docker-compose.yml
    cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  # n8n 工作流引擎
  n8n:
    image: n8nio/n8n:latest
    container_name: n8n
    restart: unless-stopped
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=n8npassword
      - N8N_HOST=localhost
      - N8N_PORT=5678
      - N8N_PROTOCOL=http
      - NODE_ENV=production
      - WEBHOOK_URL=http://localhost:5678/
      - GENERIC_TIMEZONE=Asia/Shanghai
      # AI 功能配置
      - N8N_AI_ENABLED=true
      # 数据库配置
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=n8npassword
      # 执行历史配置
      - EXECUTIONS_MODE=regular
      - EXECUTIONS_DATA_SAVE_ON_ERROR=all
      - EXECUTIONS_DATA_SAVE_ON_SUCCESS=all
      - EXECUTIONS_DATA_SAVE_ON_PROGRESS=true
      - EXECUTIONS_DATA_SAVE_MANUAL_EXECUTIONS=true
    volumes:
      - ${N8N_STORAGE}/n8n:/home/node/.n8n
    depends_on:
      - postgres
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 3G
          cpus: '2'
        reservations:
          memory: 1G
          cpus: '1'

  # PostgreSQL 数据库
  postgres:
    image: postgres:16-alpine
    container_name: n8n-postgres
    restart: unless-stopped
    environment:
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=n8npassword
      - POSTGRES_DB=n8n
    volumes:
      - ${N8N_STORAGE}/postgres:/var/lib/postgresql/data
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 1G
          cpus: '1'

  # Qdrant 向量数据库
  qdrant:
    image: qdrant/qdrant:latest
    container_name: n8n-qdrant
    restart: unless-stopped
    ports:
      - "6333:6333"
    volumes:
      - ${N8N_STORAGE}/qdrant:/qdrant/storage
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 1G
          cpus: '1'

  # Ollama 本地LLM
  ollama:
    image: ollama/ollama:latest
    container_name: n8n-ollama
    restart: unless-stopped
    ports:
      - "11434:11434"
    volumes:
      - ${N8N_STORAGE}/ollama:/root/.ollama
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 8G
          cpus: '6'
        reservations:
          memory: 4G
          cpus: '2'

networks:
  n8n-network:
    driver: bridge
EOF

    print_success "Docker Compose配置已创建"
}

# 创建环境文件
create_env_file() {
    print_step "6" "创建环境配置文件..."
    
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    cat > "$STORAGE_BASE/docker/.env" << EOF
# n8n AI Starter Kit 环境配置
# Mac Mini M4 专用

# 存储路径
N8N_STORAGE=$STORAGE_BASE

# n8n 认证 (请修改默认密码)
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=ChangeThisPassword123!

# 时区设置
TZ=Asia/Shanghai
GENERIC_TIMEZONE=Asia/Shanghai

# AI 配置
# OpenAI API Key (可选)
# OPENAI_API_KEY=sk-...

# Anthropic API Key (可选)
# ANTHROPIC_API_KEY=sk-ant-...

# Ollama 配置
OLLAMA_HOST=http://ollama:11434
OLLAMA_MODEL=llama3.2

# 数据库配置
POSTGRES_USER=n8n
POSTGRES_PASSWORD=ChangeThisPassword123!
POSTGRES_DB=n8n

# 性能调优 (M4 16GB)
NODE_OPTIONS=--max-old-space-size=3072
EOF

    print_warning "请编辑配置文件修改默认密码:"
    print_info "$STORAGE_BASE/docker/.env"
    
    print_success "环境文件已创建"
}

# 创建管理脚本
create_management_scripts() {
    print_step "7" "创建管理脚本..."
    
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    # 主管理脚本
    cat > "$STORAGE_BASE/docker/n8n-manager.sh" << 'EOF'
#!/bin/bash
# n8n AI Starter Kit 管理脚本

COMPOSE_FILE="$(dirname "$0")/docker-compose.yml"
ENV_FILE="$(dirname "$0")/.env"

# 加载环境变量
export $(grep -v '^#' "$ENV_FILE" | xargs)

case "$1" in
    start)
        echo "🚀 启动 n8n AI Starter Kit..."
        docker-compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d
        echo ""
        echo "✅ 服务已启动！"
        echo ""
        echo "📱 访问地址:"
        echo "  • n8n Web UI:       http://localhost:5678"
        echo "  • Qdrant Dashboard: http://localhost:6333/dashboard"
        echo "  • Ollama API:       http://localhost:11434"
        echo ""
        echo "🔑 默认登录:"
        echo "  用户名: $(grep N8N_BASIC_AUTH_USER "$ENV_FILE" | cut -d'=' -f2)"
        echo "  密码:   $(grep N8N_BASIC_AUTH_PASSWORD "$ENV_FILE" | cut -d'=' -f2)"
        ;;
        
    stop)
        echo "🛑 停止 n8n AI Starter Kit..."
        docker-compose -f "$COMPOSE_FILE" down
        echo "✅ 服务已停止"
        ;;
        
    restart)
        echo "🔄 重启 n8n AI Starter Kit..."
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
        echo "⬆️  更新 n8n 和组件..."
        docker-compose -f "$COMPOSE_FILE" pull
        docker-compose -f "$COMPOSE_FILE" up -d
        echo "✅ 更新完成"
        ;;
        
    backup)
        BACKUP_DIR="${N8N_STORAGE}/backups"
        mkdir -p "$BACKUP_DIR"
        BACKUP_FILE="$BACKUP_DIR/n8n-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
        
        echo "💾 创建备份..."
        docker-compose -f "$COMPOSE_FILE" stop
        tar -czf "$BACKUP_FILE" -C "$N8N_STORAGE" n8n postgres qdrant
        docker-compose -f "$COMPOSE_FILE" start
        
        echo "✅ 备份完成: $BACKUP_FILE"
        ;;
        
    shell-n8n)
        echo "🐚 进入 n8n 容器..."
        docker-compose -f "$COMPOSE_FILE" exec n8n /bin/sh
        ;;
        
    install-model)
        if [ -z "$2" ]; then
            echo "用法: $0 install-model <模型名称>"
            echo "示例: $0 install-model llama3.2"
            echo "      $0 install-model mistral"
            echo "      $0 install-model qwen2.5"
            exit 1
        fi
        echo "📥 安装Ollama模型: $2..."
        docker-compose -f "$COMPOSE_FILE" exec ollama ollama pull "$2"
        echo "✅ 模型安装完成"
        ;;
        
    list-models)
        echo "📋 已安装的Ollama模型:"
        docker-compose -f "$COMPOSE_FILE" exec ollama ollama list
        ;;
        
    *)
        echo "n8n AI Starter Kit 管理脚本"
        echo ""
        echo "用法: $0 {start|stop|restart|status|logs|update|backup|shell-n8n|install-model|list-models}"
        echo ""
        echo "命令:"
        echo "  start              - 启动所有服务"
        echo "  stop               - 停止所有服务"
        echo "  restart            - 重启所有服务"
        echo "  status             - 查看服务状态"
        echo "  logs               - 查看实时日志"
        echo "  update             - 更新所有镜像"
        echo "  backup             - 备份数据"
        echo "  shell-n8n          - 进入n8n容器"
        echo "  install-model      - 安装Ollama模型"
        echo "  list-models        - 列出已安装模型"
        exit 1
        ;;
esac
EOF

    chmod +x "$STORAGE_BASE/docker/n8n-manager.sh"
    
    # 创建启动代理
    cat > "$HOME/Library/LaunchAgents/com.n8n.ai.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.n8n.ai</string>
    <key>ProgramArguments</key>
    <array>
        <string>${STORAGE_BASE}/docker/n8n-manager.sh</string>
        <string>start</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>WorkingDirectory</key>
    <string>${STORAGE_BASE}/docker</string>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    </dict>
</dict>
</plist>
EOF

    print_success "管理脚本已创建"
}

# 安装Ollama模型
install_default_models() {
    print_step "8" "安装默认Ollama模型..."
    
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    print_info "推荐模型:"
    echo "  1. llama3.2 (3B) - 轻量级，响应快"
    echo "  2. mistral (7B) - 性能均衡"
    echo "  3. qwen2.5 (7B) - 中文支持好"
    echo "  4. 跳过此步骤，稍后手动安装"
    
    read -p "请选择要安装的模型 [1]: " model_choice
    model_choice=${model_choice:-1}
    
    # 先启动ollama服务
    cd "$STORAGE_BASE/docker"
    docker-compose up -d ollama
    
    sleep 5
    
    case $model_choice in
        1)
            print_info "安装 llama3.2..."
            docker-compose exec ollama ollama pull llama3.2
            ;;
        2)
            print_info "安装 mistral..."
            docker-compose exec ollama ollama pull mistral
            ;;
        3)
            print_info "安装 qwen2.5..."
            docker-compose exec ollama ollama pull qwen2.5
            ;;
        *)
            print_info "跳过模型安装"
            ;;
    esac
    
    docker-compose down
    
    print_success "模型安装完成"
}

# 创建别名和快捷方式
create_aliases() {
    print_step "9" "创建命令别名..."
    
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    # 添加到.zshrc
    if ! grep -q "n8n-manager" ~/.zshrc 2>/dev/null; then
        echo "" >> ~/.zshrc
        echo "# n8n AI Starter Kit 别名" >> ~/.zshrc
        echo 'alias n8n-manager="'$STORAGE_BASE'/docker/n8n-manager.sh"' >> ~/.zshrc
        echo 'alias n8n-start="'$STORAGE_BASE'/docker/n8n-manager.sh start"' >> ~/.zshrc
        echo 'alias n8n-stop="'$STORAGE_BASE'/docker/n8n-manager.sh stop"' >> ~/.zshrc
        echo 'alias n8n-logs="'$STORAGE_BASE'/docker/n8n-manager.sh logs"' >> ~/.zshrc
    fi
    
    print_success "别名已添加到 ~/.zshrc"
}

# 配置系统优化
configure_system() {
    print_step "10" "配置系统优化..."
    
    # 电源管理
    print_info "配置电源管理..."
    sudo pmset -c sleep 0 2>/dev/null || true
    sudo pmset -a displaysleep 10 2>/dev/null || true
    sudo pmset -a womp 1 2>/dev/null || true
    
    print_success "系统优化完成"
}

# 显示完成信息
show_completion() {
    STORAGE_BASE=$(cat /tmp/n8n_storage_path)
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║     n8n AI Starter Kit 部署完成！🎉                           ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    print_success "✅ n8n AI Starter Kit 已成功部署到您的 Mac Mini M4"
    echo ""
    echo "📊 部署摘要:"
    echo "  • 硬件: Mac Mini M4 16GB RAM"
    echo "  • 数据存储: $STORAGE_BASE"
    echo "  • 内存分配: n8n 3GB + Postgres 1GB + Qdrant 1GB + Ollama 8GB"
    echo "  • 包含组件: n8n + PostgreSQL + Qdrant + Ollama"
    echo ""
    echo "🚀 快速开始:"
    echo "  1. 启动服务: $STORAGE_BASE/docker/n8n-manager.sh start"
    echo "  2. 访问地址: http://localhost:5678"
    echo "  3. 默认登录:"
    echo "     用户名: admin"
    echo "     密码:   (见 .env 文件)"
    echo ""
    echo "📚 常用命令:"
    echo "  • n8n-manager start      # 启动服务"
    echo "  • n8n-manager stop       # 停止服务"
    echo "  • n8n-manager status     # 查看状态"
    echo "  • n8n-manager logs       # 查看日志"
    echo "  • n8n-manager backup     # 备份数据"
    echo "  • n8n-manager install-model llama3.2"
    echo ""
    echo "🤖 AI 功能:"
    echo "  • AI 工作流节点: n8n内置AI Agent节点"
    echo "  • 本地LLM:      Ollama (http://localhost:11434)"
    echo "  • 向量数据库:   Qdrant (http://localhost:6333)"
    echo "  • RAG检索:      通过Qdrant节点实现"
    echo ""
    echo "⚠️  重要提示:"
    echo "  1. 首次使用前请修改默认密码: $STORAGE_BASE/docker/.env"
    echo "  2. 推荐安装 Amphetamine 保持Mac唤醒"
    echo "  3. 外置SSD请保持连接以确保数据安全"
    echo "  4. 默认配置适合16GB内存，请勿过度分配"
    echo ""
    echo "📖 文档链接:"
    echo "  • n8n官方: https://docs.n8n.io/"
    echo "  • AI工作流: https://docs.n8n.io/integrations/builtin/cluster-nodes/root-nodes/"
    echo "  • Ollama: https://ollama.com/library"
    echo ""
}

# 主函数
main() {
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║  n8n AI Starter Kit for Mac Mini M4                            ║"
    echo "║  工作流自动化 + AI + 本地LLM + 向量数据库                       ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    # 请求sudo权限
    print_info "此脚本需要管理员权限来配置系统..."
    sudo -v
    
    # 保持sudo权限
    while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
    
    # 执行步骤
    check_system
    install_homebrew
    install_docker
    setup_storage
    create_docker_compose
    create_env_file
    create_management_scripts
    install_default_models
    create_aliases
    configure_system
    show_completion
}

# 错误处理
trap 'print_error "脚本执行失败，请检查错误信息"; exit 1' ERR

# 运行主函数
main
