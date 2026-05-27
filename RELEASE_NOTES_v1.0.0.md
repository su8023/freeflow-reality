# dingtalk-reality-manager v1.0.0 发布说明

**发布日期**：2026-05-27  
**主题**：真正的一键部署 + 极简开箱体验

---

## 🎯 核心目标达成

本次版本围绕用户最关心的「**部署后能不能马上用**」进行了重大重构，实现了用户确认的「**程度B + 默认固定节点**」体验：

> 运行一键安装脚本 → Xray 和面板全部就绪 → 登录面板后**自动出现一个可直接使用的默认 Reality 节点** → 复制链接即可在客户端连接。

---

## ✨ 主要新特性

### 1. 专业的一键安装脚本（install.sh）
- 同时安装 Xray + 管理面板（严格遵循**方案一：同机部署**）
- 自动创建两个 systemd 服务（`xray` + `dingtalk-reality-manager`）
- 安装过程中使用官方 `xray x25519` 生成 Reality 密钥对
- **私钥绝不进入面板数据库**，仅存在于 `/usr/local/etc/xray/config.json`（600 权限）
- 支持 `--update` 模式（更新面板时自动备份数据库）
- 安装完成后自动生成可直接使用的初始 Xray 配置（已切换为 `tms.dingtalk.com` 作为默认 SNI）

### 2. 极简开箱体验（默认节点自动导入）
- 首次登录面板后，系统会**自动导入**安装时创建的默认 Reality 节点
- 节点名称：「默认 Reality 节点」
- 默认配置：端口 443 + XHTTP + Reality + `tms.dingtalk.com`
- 用户登录后即可直接点击「复制客户端链接」，无需手动添加节点
- 完全符合「部署完后不用再配置很多东西」的需求

### 3. Xray 服务端管理（网页直接控制）
- 新增醒目的「Xray 服务状态」卡片
- 支持一键 **启动 / 停止 / 重启** Xray
- 实时显示运行状态、PID、启动时间
- 可查看最近的 journalctl 日志
- Xray 未安装时给出友好提示和安装引导

### 4. 完整配置与密钥管理
- 支持生成**生产级完整 config.json**（包含 log、api/stats、routing、多 inbound）
- 面板可直接读取和在线编辑 `/usr/local/etc/xray/config.json`（带自动备份和 `xray -test` 验证）
- 添加节点时自动将带真实私钥的 inbound 注入到 Xray 配置中
- 后续修改 SNI、端口、ShortID、添加多个节点等**全部通过网页界面完成**（无需手动改服务器文件）

---

## 📦 安装 / 升级方式

### 全新部署（推荐）
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)
```

### 更新面板（保留数据）
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh) --update
```

安装完成后访问 `http://你的服务器IP:8788` 即可。

---

## 🔐 安全改进

- Reality 私钥生成和存储严格遵循 `ARCHITECTURE.md` 规范
- 数据库中**永远只保存 public_key**
- 新增 `.gitignore`，避免误提交数据库和敏感文件
- 清理了历史远程仓库中残留的个人 Token

---

## 📁 主要文件变更

- 新增 `install.sh`（核心一键部署脚本）
- 新增 `ARCHITECTURE.md`（架构决策文档）
- 新增 `.gitignore`
- `app.py`：集成 Xray 服务控制 + 默认节点自动导入逻辑
- `models.py`：完整 config 生成、密钥安全处理、自动导入默认节点函数
- `templates/dashboard.html`：新增 Xray 状态卡片 + 完整配置管理界面

---

## 🛠️ 内部开发亮点

本次版本采用**三个专业 Agent 并行开发**模式：
- 轨道A：安装部署专家（install.sh）
- 轨道B：Xray 运行时控制专家
- 轨道C：配置与密钥管理专家

最终通过主线程集成与体验打磨，高效完成了从「配置生成工具」到「真正可一键部署使用」的转变。

---

## ⚠️ 注意事项

- 目前为**同机部署模式**（面板与 Xray 在同一台服务器）
- 默认使用 443 端口 + `tms.dingtalk.com` SNI
- 首次注册账号后系统会自动创建默认节点
- 生产环境建议配合 Nginx/Caddy 反向代理 + HTTPS + 防火墙

---

## 后续计划（Roadmap）

- 节点连通性测试功能
- 安装脚本进一步智能化（端口冲突检测、自动申请证书等）
- 安全性增强（secret_key 环境变量、多用户基础支持）
- 完善 README 和部署文档

---

**感谢使用 dingtalk-reality-manager！**

如有问题欢迎提交 Issue 或讨论。