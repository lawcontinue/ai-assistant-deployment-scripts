#!/bin/bash
###############################################################################
# OpenClaw Mac Mini M4 一键部署脚本
# 适用配置: Mac Mini M4, 16GB RAM, 256GB内置 + 1TB外置SSD
# 作者: AI Assistant
# 版本: 1.0.0
###############################################################################

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查系统要求
check_requirements() {
    print_info "检查系统要求..."
    
    # 检查macOS版本
    OS_VERSION=$(sw_vers -productVersion)
    print_info "macOS版本: $OS_VERSION"
    
    # 检查内存
    RAM_GB=$(system_profiler SPHardwareDataType | grep "Memory:" | awk '{print $2}')
    print_info "内存容量: ${RAM_GB}GB"
    
    if [ "$RAM_GB" -lt 8 ]; then
        print_error "内存不足8GB，建议至少16GB"
        exit 1
    fi
    
    # 检查是否为Apple Silicon
    CPU_TYPE=$(uname -m)
    if [ "$CPU_TYPE" != "arm64" ]; then
        print_warning "当前不是Apple Silicon架构，部分优化可能不适用"
    else
        print_success "检测到Apple Silicon (M4)"
    fi
    
    # 检查外置SSD
    print_info "检查外置存储..."
    EXTERNAL_DISKS=$(diskutil list external | grep "SSD\|SSD\|外置" | wc -l)
    if [ "$EXTERNAL_DISKS" -eq 0 ]; then
        print_warning "未检测到外置SSD，将使用内置存储"
        USE_EXTERNAL=false
    else
        print_success "检测到外置存储设备"
        USE_EXTERNAL=true
    fi
}

# 安装Homebrew
install_homebrew() {
    print_info "检查并安装Homebrew..."
    if command -v brew &> /dev/null; then
        print_success "Homebrew已安装"
        brew update
    else
        print_info "正在安装Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        # 添加到PATH
        if [[ $CPU_TYPE == "arm64" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
            eval "$(/opt/homebrew/bin/brew shellenv)"
        else
            echo 'eval "$(/usr/local/bin/brew shellenv)"' >> ~/.zprofile
            eval "$(/usr/local/bin/brew shellenv)"
        fi
        print_success "Homebrew安装完成"
    fi
}

# 安装Node.js
install_nodejs() {
    print_info "检查并安装Node.js..."
    if command -v node &> /dev/null; then
        NODE_VERSION=$(node --version | cut -d'v' -f2 | cut -d'.' -f1)
        if [ "$NODE_VERSION" -ge 22 ]; then
            print_success "Node.js版本 $(node --version) 符合要求"
        else
            print_warning "Node.js版本过低，正在升级..."
            brew install node@22
            brew link node@22 --force
        fi
    else
        print_info "正在安装Node.js 22..."
        brew install node@22
        brew link node@22 --force
        print_success "Node.js安装完成"
    fi
    
    # 安装pnpm
    if ! command -v pnpm &> /dev/null; then
        print_info "正在安装pnpm..."
        npm install -g pnpm
        print_success "pnpm安装完成"
    else
        print_success "pnpm已安装"
    fi
}

# 配置外置SSD存储
setup_external_storage() {
    print_info "配置外置存储..."
    
    EXTERNAL_PATH=""
    
    # 自动检测外置SSD
    VOLUMES=($(ls /Volumes/ | grep -v "Macintosh HD" | grep -v "com.apple"))
    
    if [ ${#VOLUMES[@]} -eq 0 ]; then
        print_warning "未找到外置卷，使用默认位置 ~/.openclaw"
        EXTERNAL_PATH="$HOME/.openclaw"
    elif [ ${#VOLUMES[@]} -eq 1 ]; then
        EXTERNAL_PATH="/Volumes/${VOLUMES[0]}/openclaw-data"
        print_info "使用外置卷: ${VOLUMES[0]}"
    else
        print_info "发现多个外置卷:"
        for i in "${!VOLUMES[@]}"; do
            echo "  $((i+1)). ${VOLUMES[$i]}"
        done
        read -p "请选择外置卷编号 (默认1): " choice
        choice=${choice:-1}
        EXTERNAL_PATH="/Volumes/${VOLUMES[$((choice-1))]}/openclaw-data"
    fi
    
    # 创建目录结构
    mkdir -p "$EXTERNAL_PATH"/{config,memory,logs,models}
    
    # 设置权限
    chmod 755 "$EXTERNAL_PATH"
    
    # 创建软链接
    if [ -d "$HOME/.openclaw" ] && [ ! -L "$HOME/.openclaw" ]; then
        print_info "备份现有配置..."
        mv "$HOME/.openclaw" "$HOME/.openclaw.backup.$(date +%Y%m%d)"
    fi
    
    if [ ! -L "$HOME/.openclaw" ]; then
        ln -sf "$EXTERNAL_PATH" "$HOME/.openclaw"
    fi
    
    print_success "外置存储配置完成: $EXTERNAL_PATH"
    
    # 保存配置路径供后续使用
    echo "$EXTERNAL_PATH" > /tmp/openclaw_storage_path
}

# 安装OpenClaw
install_openclaw() {
    print_info "安装OpenClaw..."
    
    # 使用官方安装脚本
    curl -fsSL https://openclaw.ai/install.sh | bash
    
    # 或者使用npm安装
    # npm install -g openclaw
    
    print_success "OpenClaw安装完成"
}

# 配置OpenClaw
configure_openclaw() {
    print_info "配置OpenClaw..."
    
    # 初始化配置
    if [ ! -d "$HOME/.openclaw/config" ]; then
        mkdir -p "$HOME/.openclaw/config"
    fi
    
    # 创建基本配置文件
    cat > "$HOME/.openclaw/config/settings.json" << 'EOF'
{
  "agent": {
    "name": "Moltbot",
    "defaultModel": "claude-3-5-sonnet-20241022",
    "memoryEnabled": true,
    "maxContextTokens": 128000
  },
  "system": {
    "autoStart": true,
    "logLevel": "info",
    "memoryPath": "~/.openclaw/memory",
    "maxMemorySize": "10GB"
  },
  "appleSilicon": {
    "optimizeForM4": true,
    "useANE": true,
    "memoryPressure": "balanced"
  },
  "security": {
    "sandboxEnabled": true,
    "approvalRequired": true,
    "autoApproveSafeCommands": false
  }
}
EOF
    
    print_success "基础配置完成"
}

# 创建LaunchAgent实现开机自启
create_launch_agent() {
    print_info "配置开机自启动..."
    
    LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
    mkdir -p "$LAUNCH_AGENTS_DIR"
    
    # 创建plist文件
    cat > "$LAUNCH_AGENTS_DIR/com.openclaw.agent.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.openclaw.agent</string>
    <key>ProgramArguments</key>
    <array>
        <string>/opt/homebrew/bin/openclaw</string>
        <string>start</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
    <key>StandardOutPath</key>
    <string>$HOME/.openclaw/logs/launchagent.out.log</string>
    <key>StandardErrorPath</key>
    <string>$HOME/.openclaw/logs/launchagent.err.log</string>
    <key>WorkingDirectory</key>
    <string>$HOME</string>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
        <key>HOME</key>
        <string>$HOME</string>
    </dict>
</dict>
</plist>
EOF
    
    # 加载服务
    launchctl unload "$LAUNCH_AGENTS_DIR/com.openclaw.agent.plist" 2>/dev/null || true
    launchctl load "$LAUNCH_AGENTS_DIR/com.openclaw.agent.plist"
    
    print_success "开机自启动配置完成"
}

# 配置电源管理（防止休眠）
configure_power_settings() {
    print_info "配置电源管理设置..."
    
    # 防止显示器休眠
    sudo pmset -a displaysleep 0
    
    # 防止系统休眠（需接电源）
    sudo pmset -c sleep 0
    
    # 硬盘休眠时间
    sudo pmset -a disksleep 0
    
    # 启用唤醒网络访问
    sudo pmset -a womp 1
    
    print_success "电源管理配置完成"
    print_warning "注意：系统将在接电源时保持唤醒状态"
}

# 安装推荐应用
install_recommended_apps() {
    print_info "安装推荐应用..."
    
    # Amphetamine - 保持Mac唤醒
    if ! mdfind "kMDItemCFBundleIdentifier == 'com.if.Amphetamine'" | grep -q Amphetamine; then
        print_info "推荐安装 Amphetamine 用于保持系统唤醒"
        print_info "可从 Mac App Store 免费下载"
    fi
    
    # 安装监控工具（可选）
    read -p "是否安装监控工具 (htop, tmux)? [y/N]: " install_monitor
    if [[ $install_monitor =~ ^[Yy]$ ]]; then
        brew install htop tmux
        print_success "监控工具安装完成"
    fi
}

# 验证安装
verify_installation() {
    print_info "验证安装..."
    
    # 检查OpenClaw命令
    if command -v openclaw &> /dev/null; then
        print_success "OpenClaw命令可用"
        openclaw --version
    else
        print_error "OpenClaw命令未找到，请检查安装"
        exit 1
    fi
    
    # 检查配置目录
    if [ -d "$HOME/.openclaw" ]; then
        print_success "配置目录存在"
    else
        print_error "配置目录不存在"
        exit 1
    fi
    
    # 检查磁盘空间
    AVAILABLE=$(df -h "$HOME/.openclaw" | awk 'NR==2 {print $4}')
    print_info "可用存储空间: $AVAILABLE"
    
    print_success "✅ OpenClaw安装验证完成！"
}

# 创建管理脚本
create_management_scripts() {
    print_info "创建管理脚本..."
    
    # 创建快捷命令
    cat > "$HOME/.openclaw/openclaw-manager.sh" << 'EOF'
#!/bin/bash
# OpenClaw 管理脚本

case "$1" in
    start)
        echo "启动 OpenClaw..."
        openclaw start
        ;;
    stop)
        echo "停止 OpenClaw..."
        launchctl unload ~/Library/LaunchAgents/com.openclaw.agent.plist 2>/dev/null
        pkill -f openclaw
        ;;
    restart)
        echo "重启 OpenClaw..."
        launchctl unload ~/Library/LaunchAgents/com.openclaw.agent.plist 2>/dev/null
        sleep 2
        launchctl load ~/Library/LaunchAgents/com.openclaw.agent.plist
        ;;
    status)
        if pgrep -f "openclaw" > /dev/null; then
            echo "OpenClaw 正在运行"
            openclaw health
        else
            echo "OpenClaw 未运行"
        fi
        ;;
    logs)
        tail -f ~/.openclaw/logs/*.log
        ;;
    backup)
        BACKUP_FILE="~/.openclaw/backup-$(date +%Y%m%d-%H%M%S).tar.gz"
        tar -czf "$BACKUP_FILE" ~/.openclaw/config ~/.openclaw/memory
        echo "备份已创建: $BACKUP_FILE"
        ;;
    *)
        echo "用法: $0 {start|stop|restart|status|logs|backup}"
        exit 1
        ;;
esac
EOF
    
    chmod +x "$HOME/.openclaw/openclaw-manager.sh"
    
    # 创建别名
    if ! grep -q "openclaw-manager" ~/.zshrc 2>/dev/null; then
        echo 'alias oc-manager="~/.openclaw/openclaw-manager.sh"' >> ~/.zshrc
        echo 'alias oc-start="openclaw start"' >> ~/.zshrc
        echo 'alias oc-logs="tail -f ~/.openclaw/logs/*.log"' >> ~/.zshrc
    fi
    
    print_success "管理脚本创建完成"
}

# 显示安装摘要
show_summary() {
    STORAGE_PATH=$(cat /tmp/openclaw_storage_path 2>/dev/null || echo "$HOME/.openclaw")
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║            OpenClaw Mac Mini M4 部署完成！                      ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    print_success "✅ OpenClaw 已成功部署到您的 Mac Mini M4"
    echo ""
    echo "📊 部署摘要:"
    echo "  • 硬件: Mac Mini M4 16GB RAM"
    echo "  • 数据存储: $STORAGE_PATH"
    echo "  • 内存优化: 已启用 Apple Silicon 专用优化"
    echo "  • 自启动: 已配置 LaunchAgent"
    echo "  • 电源管理: 已优化 24/7 运行"
    echo ""
    echo "🚀 快速开始:"
    echo "  • 启动: openclaw start"
    echo "  • 管理: oc-manager {start|stop|restart|status|logs|backup}"
    echo "  • 配置: ~/.openclaw/config/settings.json"
    echo "  • 日志: ~/.openclaw/logs/"
    echo ""
    echo "⚠️  重要提示:"
    echo "  1. 首次运行请执行: openclaw init 或 openclaw configure"
    echo "  2. 配置 API 密钥: openclaw configure"
    echo "  3. 推荐安装 Amphetamine 防止休眠"
    echo "  4. 定期备份重要数据到 ~/.openclaw/backup-*.tar.gz"
    echo ""
    echo "📚 文档链接:"
    echo "  • 官方文档: https://openclawcn.com/docs/"
    echo "  • 配置指南: https://openclawcn.com/docs/start/configure/"
    echo "  • GitHub: https://github.com/openclaw/openclaw"
    echo ""
}

# 主函数
main() {
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║     OpenClaw Mac Mini M4 一键部署脚本 v1.0.0                  ║"
    echo "║     专为 Apple Silicon 优化 | 支持外置SSD扩展                 ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    # 请求管理员权限（用于电源管理设置）
    print_info "此脚本需要管理员权限来配置电源管理..."
    sudo -v
    
    # 保持sudo权限
    while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
    
    # 执行安装步骤
    check_requirements
    install_homebrew
    install_nodejs
    setup_external_storage
    install_openclaw
    configure_openclaw
    create_launch_agent
    configure_power_settings
    install_recommended_apps
    verify_installation
    create_management_scripts
    show_summary
}

# 错误处理
trap 'print_error "脚本执行失败，请检查错误信息"; exit 1' ERR

# 运行主函数
main
