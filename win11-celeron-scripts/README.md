# Windows 11 + Intel Celeron 6305RE 部署指南

## 📋 设备规格分析

| 规格 | 参数 | 说明 |
|------|------|------|
| **处理器** | Intel Celeron 6305RE @ 1.80GHz | 2核2线程，低端性能 |
| **内存** | 16GB (7.75GB可用) | 集成显卡占用，实际可用~8GB |
| **系统** | Windows 11 专业版 24H2 | 64位 |
| **存储** | 需用户确认 | 建议有SSD |

## ⚠️ 重要性能提示

### 处理器限制
- **Celeron 6305RE** 是入门级处理器
- 仅2核2线程，基础频率1.8GHz
- **不适合**运行大型本地模型（>7B参数）
- **适合**轻量级AI应用和云端API调用

### 内存限制
- 实际可用内存约 **7.75GB**
- 系统占用约 **3-4GB**
- 留给AI应用的只有 **3-4GB**
- **必须**使用云端API，不能本地运行大模型

## 🎯 推荐方案（按性能排序）

### 方案1: n8n + 云端AI（推荐）⭐⭐⭐⭐⭐
```powershell
.\n8n-win11-install.ps1
```
- **内存需求**: 2-3GB
- **CPU需求**: 低
- **特点**: 使用云端AI API，不占用本地资源
- **适合**: 工作流自动化 + 云端AI

### 方案2: AnythingLLM + 云端AI ⭐⭐⭐⭐
```powershell
.\anythingllm-win11-install.ps1
```
- **内存需求**: 2-3GB
- **CPU需求**: 低
- **特点**: 知识库使用云端嵌入和LLM
- **适合**: 知识库问答

### 方案3: OpenClaw（精简版）⭐⭐⭐
```powershell
.\openclaw-win11-lite.ps1
```
- **内存需求**: 3-4GB
- **CPU需求**: 中
- **特点**: 禁用本地模型，仅使用云端API
- **适合**: 个人AI助理

## 🚫 不推荐在本设备上运行

| 方案 | 原因 |
|------|------|
| **Ollama本地模型** | Celeron无法流畅运行任何本地LLM |
| **CrewAI** | 资源需求过高 |
| **LangGraph** | 需要更多内存和CPU |
| **>3B参数的模型** | 性能严重不足 |

## 💡 优化建议

### 1. 必须使用云端API
```yaml
推荐API提供商:
  - OpenAI: GPT-4o-mini (便宜快速)
  - Anthropic: Claude 3 Haiku (性价比高)
  - Groq: 极速推理 (Llama 3.1 70B)
  - 国内: 通义千问、文心一言
```

### 2. Windows性能优化
```powershell
# 运行优化脚本
.\optimize-windows.ps1
```

### 3. 禁用不必要的服务
- 关闭Windows搜索索引（减少磁盘占用）
- 禁用视觉效果
- 关闭OneDrive同步（如果不用）

### 4. 使用Docker Desktop WSL2后端
- 比Hyper-V更轻量
- 启动更快

## 📊 资源分配建议

```
总可用内存: ~7.75GB
系统保留:   ~3GB
─────────────────
可用:       ~4.5GB

推荐分配:
  n8n:          1.5GB
  PostgreSQL:   512MB
  其他服务:     512MB
  系统缓冲:     1GB+
```

## 🚀 快速开始

### 第一步: 系统检查
```powershell
# 检查硬件
.\check-system.ps1
```

### 第二步: 安装依赖
```powershell
# 安装Docker Desktop、WSL2、Git等
.\install-prerequisites.ps1
```

### 第三步: 选择方案部署
```powershell
# 推荐: n8n（最轻量且功能强大）
.\n8n-win11-install.ps1

# 或: AnythingLLM（知识库）
.\anythingllm-win11-install.ps1

# 或: OpenClaw（AI助理）
.\openclaw-win11-lite.ps1
```

## ⚠️ 免责声明

**本设备性能有限**：
- Celeron 6305RE不适合AI计算任务
- 仅建议用于轻量级AI应用
- 所有重计算应使用云端API
- 本地仅运行管理界面和轻量服务

**预期性能**：
- 响应时间: 3-10秒（依赖API）
- 并发: 1-2个请求
- 稳定性: 24/7运行可能需定期重启

## 🔧 故障排查

### 问题1: 内存不足
```powershell
# 查看内存使用
Get-Process | Sort-Object WorkingSet -Descending | Select-Object -First 10 Name, WorkingSet

# 关闭不必要的服务
Stop-Service -Name "WSearch"  # 关闭Windows搜索
```

### 问题2: CPU占用100%
```powershell
# 限制Docker CPU使用
# 在Docker Desktop设置中限制为1核
```

### 问题3: Docker启动缓慢
- 确保启用WSL2后端
- 分配足够的Swap空间（2-4GB）

## 📞 技术支持

- n8n: https://docs.n8n.io/
- AnythingLLM: https://docs.anythingllm.com/
- OpenClaw: https://openclawcn.com/docs/

---

**最后更新**: 2026-02-12  
**适配版本**: Windows 11 24H2  
**适用设备**: Intel Celeron 6305RE + 16GB RAM
