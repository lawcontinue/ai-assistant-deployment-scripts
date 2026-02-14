#!/bin/bash
###############################################################################
# AnythingLLM + Ollama Mac Mini M4 一键部署脚本
# 功能: 本地知识库 + RAG检索 + AI问答
# 资源占用低，适合 Mac Mini M4 16GB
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

print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_step() { echo -e "${CYAN}[STEP $1]${NC} $2"; }

# 检查系统
check_system() {
    print_step "1" "检查系统环境..."
    
    OS_VERSION=$(sw_vers -productVersion)
    print_info "macOS版本: $OS_VERSION"
    
    ARCH=$(uname -m)
    if [ "$ARCH" == "arm64" ]; then
        print_success "检测到Apple Silicon (M4)"
    else
        print_warning "当前不是Apple Silicon架构"
    fi
    
    RAM_GB=$(system_profiler SPHardwareDataType | grep "Memory:" | awk '{print $2}')
    print_info "内存容量: ${RAM_GB}GB"
    
    if [ "$RAM_GB" -lt 8 ]; then
        print_error "内存不足8GB，建议至少16GB"
        exit 1
    fi
}

# 安装Homebrew
install_homebrew() {
    print_step "2" "检查Homebrew..."
    if command -v brew &> /dev/null; then
        print_success "Homebrew已安装"
    else
        print_info "正在安装Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        if [[ $(uname -m) == "arm64" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
        print_success "Homebrew安装完成"
    fi
}

# 安装Ollama
install_ollama() {
    print_step "3" "安装Ollama..."
    if command -v ollama &> /dev/null; then
        print_success "Ollama已安装: $(ollama --version)"
    else
        print_info "正在安装Ollama..."
        brew install ollama
        print_success "Ollama安装完成"
    fi
    
    # 启动Ollama服务
    print_info "启动Ollama服务..."
    brew services start ollama 2>/dev/null || true
    sleep 3
}

# 安装AnythingLLM Desktop
install_anythingllm() {
    print_step "4" "安装AnythingLLM..."
    
    if [ -d "/Applications/AnythingLLM.app" ]; then
        print_success "AnythingLLM Desktop已安装"
    else
        print_info "正在下载AnythingLLM..."
        
        # 检测架构
        if [[ $(uname -m) == "arm64" ]]; then
            DMG_URL="https://s3.us-west-1.amazonaws.com/public.useanything.com/latest/AnythingLLMDesktop-AppleSilicon.dmg"
            DMG_NAME="AnythingLLMDesktop-AppleSilicon.dmg"
        else
            DMG_URL="https://s3.us-west-1.amazonaws.com/public.useanything.com/latest/AnythingLLMDesktop.dmg"
            DMG_NAME="AnythingLLMDesktop.dmg"
        fi
        
        cd ~/Downloads
        curl -LO "$DMG_URL"
        
        print_info "正在挂载DMG..."
        hdiutil attach "$DMG_NAME"
        
        print_info "正在安装应用..."
        cp -R "/Volumes/AnythingLLM/AnythingLLM.app" /Applications/
        
        print_info "卸载DMG..."
        hdiutil detach "/Volumes/AnythingLLM" -force
        
        rm -f "$DMG_NAME"
        print_success "AnythingLLM安装完成"
    fi
}

# 配置外置SSD存储
setup_storage() {
    print_step "5" "配置外置SSD存储..."
    
    EXTERNAL_VOLUMES=($(ls /Volumes/ | grep -v "Macintosh HD" | grep -v "com.apple"))
    
    if [ ${#EXTERNAL_VOLUMES[@]} -eq 0 ]; then
        print_warning "未检测到外置SSD，使用默认路径"
        STORAGE_BASE="$HOME/.anythingllm"
    else
        print_info "发现外置卷:"
        for i in "${!EXTERNAL_VOLUMES[@]}"; do
            SIZE=$(df -h "/Volumes/${EXTERNAL_VOLUMES[$i]}" 2>/dev/null | awk 'NR==2 {print $2}')
            echo "  [$((i+1))] ${EXTERNAL_VOLUMES[$i]} (${SIZE})"
        done
        
        read -p "请选择用于存储的外置卷编号 [1]: " selection
        selection=${selection:-1}
        
        if [ "$selection" -le "${#EXTERNAL_VOLUMES[@]}" ]; then
            SELECTED_VOLUME="${EXTERNAL_VOLUMES[$((selection-1))]}"
            STORAGE_BASE="/Volumes/${SELECTED_VOLUME}/anythingllm-data"
            print_success "使用外置卷: $SELECTED_VOLUME"
        else
            STORAGE_BASE="$HOME/.anythingllm"
            print_warning "无效选择，使用默认路径"
        fi
    fi
    
    mkdir -p "$STORAGE_BASE"/{documents,vectors,models,backups}
    chmod 755 "$STORAGE_BASE"
    
    echo "$STORAGE_BASE" > /tmp/anythingllm_storage_path
    
    print_success "存储配置完成: $STORAGE_BASE"
}

# 安装推荐模型
install_models() {
    print_step "6" "安装本地模型..."
    
    echo "推荐模型:"
    echo "  1. llama3.2 (3B) - 轻量级，速度快"
    echo "  2. mistral (7B) - 性能好，推荐"
    echo "  3. qwen2.5 (7B) - 中文优秀"
    echo "  4. nomic-embed-text - 嵌入模型（推荐安装）"
    echo "  5. 安装多个推荐模型"
    echo "  6. 跳过，稍后手动安装"
    
    read -p "请选择 [5]: " model_choice
    model_choice=${model_choice:-5}
    
    case $model_choice in
        1)
            print_info "安装 llama3.2..."
            ollama pull llama3.2
            ;;
        2)
            print_info "安装 mistral..."
            ollama pull mistral
            ;;
        3)
            print_info "安装 qwen2.5..."
            ollama pull qwen2.5
            ;;
        4)
            print_info "安装 nomic-embed-text..."
            ollama pull nomic-embed-text
            ;;
        5)
            print_info "安装推荐模型套件..."
            ollama pull llama3.2
            ollama pull nomic-embed-text
            print_info "如需更好的中文支持，可以额外安装 qwen2.5"
            ;;
        *)
            print_info "跳过模型安装"
            ;;
    esac
    
    print_success "模型安装完成"
}

# 创建管理脚本
create_management_scripts() {
    print_step "7" "创建管理脚本..."
    
    STORAGE_BASE=$(cat /tmp/anythingllm_storage_path)
    
    cat > "$STORAGE_BASE/anythingllm-manager.sh" << 'EOF'
#!/bin/bash
# AnythingLLM + Ollama 管理脚本

OLLAMA_STORAGE=$(cat /tmp/anythingllm_storage_path 2>/dev/null || echo "$HOME/.anythingllm")

case "$1" in
    start)
        echo "🚀 启动 Ollama 服务..."
        brew services start ollama
        
        echo "📱 启动 AnythingLLM..."
        open -a AnythingLLM
        
        echo ""
        echo "✅ 服务已启动！"
        echo ""
        echo "访问方式:"
        echo "  • AnythingLLM Desktop: 应用程序"
        echo "  • Ollama API: http://localhost:11434"
        echo ""
        ;;
        
    stop)
        echo "🛑 停止服务..."
        brew services stop ollama
        pkill -f "AnythingLLM"
        echo "✅ 服务已停止"
        ;;
        
    restart)
        echo "🔄 重启服务..."
        brew services restart ollama
        echo "✅ 服务已重启"
        ;;
        
    status)
        echo "📊 服务状态:"
        if pgrep -f "ollama" > /dev/null; then
            echo "  Ollama: 运行中"
        else
            echo "  Ollama: 未运行"
        fi
        
        if pgrep -f "AnythingLLM" > /dev/null; then
            echo "  AnythingLLM: 运行中"
        else
            echo "  AnythingLLM: 未运行"
        fi
        
        echo ""
        echo "已安装模型:"
        ollama list
        ;;
        
    models)
        echo "📋 模型管理"
        echo ""
        echo "已安装:"
        ollama list
        echo ""
        echo "安装新模型: ollama pull <模型名>"
        echo "删除模型:   ollama rm <模型名>"
        echo "运行模型:   ollama run <模型名>"
        ;;
        
    install)
        if [ -z "$2" ]; then
            echo "用法: $0 install <模型名>"
            echo ""
            echo "推荐模型:"
            echo "  llama3.2          - 轻量级 (3B)"
            echo "  mistral           - 性能均衡 (7B)"
            echo "  qwen2.5           - 中文优秀 (7B)"
            echo "  nomic-embed-text  - 嵌入模型"
            exit 1
        fi
        echo "📥 安装模型: $2..."
        ollama pull "$2"
        echo "✅ 安装完成"
        ;;
        
    backup)
        BACKUP_DIR="$OLLAMA_STORAGE/backups"
        mkdir -p "$BACKUP_DIR"
        BACKUP_FILE="$BACKUP_DIR/anythingllm-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
        
        echo "💾 创建备份..."
        tar -czf "$BACKUP_FILE" -C "$OLLAMA_STORAGE" documents vectors
        echo "✅ 备份完成: $BACKUP_FILE"
        ;;
        
    *)
        echo "AnythingLLM + Ollama 管理脚本"
        echo ""
        echo "用法: $0 {start|stop|restart|status|models|install|backup}"
        echo ""
        echo "命令:"
        echo "  start      - 启动所有服务"
        echo "  stop       - 停止所有服务"
        echo "  restart    - 重启服务"
        echo "  status     - 查看状态"
        echo "  models     - 查看已安装模型"
        echo "  install    - 安装新模型"
        echo "  backup     - 备份数据"
        exit 1
        ;;
esac
EOF

    chmod +x "$STORAGE_BASE/anythingllm-manager.sh"
    
    # 添加别名
    if ! grep -q "anythingllm-manager" ~/.zshrc 2>/dev/null; then
        echo "" >> ~/.zshrc
        echo "# AnythingLLM 别名" >> ~/.zshrc
        echo 'alias al-manager="'$STORAGE_BASE'/anythingllm-manager.sh"' >> ~/.zshrc
        echo 'alias al-start="'$STORAGE_BASE'/anythingllm-manager.sh start"' >> ~/.zshrc
        echo 'alias al-stop="'$STORAGE_BASE'/anythingllm-manager.sh stop"' >> ~/.zshrc
    fi
    
    print_success "管理脚本已创建"
}

# 配置系统
configure_system() {
    print_step "8" "配置系统优化..."
    
    STORAGE_BASE=$(cat /tmp/anythingllm_storage_path)
    
    # 禁用Spotlight索引
    if [ "$STORAGE_BASE" != "$HOME/.anythingllm" ]; then
        print_info "禁用外置SSD的Spotlight索引..."
        sudo mdutil -i off "$STORAGE_BASE" 2>/dev/null || true
    fi
    
    # 电源管理
    sudo pmset -c sleep 0 2>/dev/null || true
    sudo pmset -a displaysleep 10 2>/dev/null || true
    
    print_success "系统配置完成"
}

# 创建快速上手指南
create_guide() {
    print_step "9" "创建使用指南..."
    
    STORAGE_BASE=$(cat /tmp/anythingllm_storage_path)
    
    cat > "$STORAGE_BASE/快速上手指南.md" << 'EOF'
# AnythingLLM + Ollama 快速上手指南

## 🚀 启动
```bash
# 启动所有服务
./anythingllm-manager.sh start

# 或分别启动
brew services start ollama
open -a AnythingLLM
```

## 📚 第一步：创建工作区
1. 打开 AnythingLLM Desktop
2. 点击 "+ New Workspace"
3. 输入工作区名称（如：个人知识库）

## 📄 第二步：上传文档
1. 在工作区中点击 "Upload"
2. 支持格式：PDF、Word、TXT、Markdown
3. 文档会自动向量化存储

## 🤖 第三步：选择AI模型
1. 点击左下角设置图标
2. 选择 "LLM Preference"
3. 选择 "Ollama"
4. 选择已安装的模型（如 llama3.2）

## 💬 开始对话
1. 选择工作区
2. 在聊天框输入问题
3. AI会基于文档内容回答

## 🔧 高级功能

### 嵌入模型配置
1. 设置 -> Embedder Preference
2. 选择 "Ollama"
3. 选择 "nomic-embed-text"

### 向量数据库
- 默认使用 LanceDB（内置）
- 可切换至其他向量数据库

### API访问
```bash
# Ollama API
curl http://localhost:11434/api/generate -d '{
  "model": "llama3.2",
  "prompt": "你好"
}'
```

## 📖 推荐工作流程
1. 收集文档 → 放入工作区
2. 向量化处理 → 自动完成
3. 提问测试 → 验证检索效果
4. 持续迭代 → 添加更多文档

## 💡 使用技巧
- 文档越结构化，检索效果越好
- 使用分隔符区分不同主题
- 定期更新向量数据库
- 使用提示词工程优化回答

## 🔗 有用链接
- AnythingLLM Docs: https://docs.anythingllm.com/
- Ollama Models: https://ollama.com/library
- GitHub: https://github.com/Mintplex-Labs/anything-llm
EOF

    print_success "使用指南已创建: $STORAGE_BASE/快速上手指南.md"
}

# 显示完成信息
show_completion() {
    STORAGE_BASE=$(cat /tmp/anythingllm_storage_path)
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║  AnythingLLM + Ollama 部署完成！🎉                            ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    print_success "✅ 本地知识库系统已成功部署"
    echo ""
    echo "📊 部署摘要:"
    echo "  • 硬件: Mac Mini M4 16GB RAM"
    echo "  • 数据存储: $STORAGE_BASE"
    echo "  • 内存占用: 4-6GB"
    echo "  • 包含组件: AnythingLLM Desktop + Ollama"
    echo ""
    echo "🚀 快速开始:"
    echo "  1. 启动服务: $STORAGE_BASE/anythingllm-manager.sh start"
    echo "  2. 打开 AnythingLLM Desktop 应用"
    echo "  3. 创建工作区并上传文档"
    echo "  4. 开始AI对话！"
    echo ""
    echo "📚 管理命令:"
    echo "  • al-manager start     # 启动服务"
    echo "  • al-manager stop      # 停止服务"
    echo "  • al-manager status    # 查看状态"
    echo "  • al-manager models    # 查看模型"
    echo "  • al-manager install <模型名>"
    echo ""
    echo "🤖 已安装模型:"
    ollama list 2>/dev/null || echo "  (稍后使用 al-manager models 查看)"
    echo ""
    echo "📖 详细指南: $STORAGE_BASE/快速上手指南.md"
    echo ""
    echo "⚠️  提示:"
    echo "  • 首次启动可能需要下载嵌入模型"
    echo "  • 推荐安装 Amphetamine 保持Mac唤醒"
    echo "  • 更多模型可在 https://ollama.com/library 查找"
    echo ""
}

# 主函数
main() {
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║  AnythingLLM + Ollama for Mac Mini M4                          ║"
    echo "║  本地知识库 + RAG检索 + AI问答                                  ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    # 请求sudo权限
    print_info "此脚本需要管理员权限..."
    sudo -v
    
    while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
    
    # 执行步骤
    check_system
    install_homebrew
    install_ollama
    install_anythingllm
    setup_storage
    install_models
    create_management_scripts
    configure_system
    create_guide
    show_completion
}

# 错误处理
trap 'print_error "脚本执行失败"; exit 1' ERR

# 运行主函数
main
