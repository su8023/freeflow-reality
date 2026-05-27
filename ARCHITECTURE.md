# dingtalk-reality-manager 架构决策文档

## 当前核心决策（2026-05）

### 部署模式：方案一（同机部署）

**决定**：面板与 Xray 运行在**同一台服务器**上。

- 一个面板实例管理本机的单个 Xray 服务。
- 未来如果需要管理多台，可通过部署多个面板实例或演进为集中管理版。
- 优点：实现复杂度低、权限边界清晰、状态获取准确、适合个人/小团队使用场景。

### 目标用户场景

- 用户在一台 VPS 上同时运行：
  - 本 Flask 面板（端口 8788）
  - Xray Reality 服务（标准路径）
- 用户通过网页即可完成：
  - Xray 的一键安装与升级
  - 管理多个 Reality inbound（不同端口 / 不同 ShortID / 不同 SNI）
  - 实时查看 Xray 运行状态
  - 启停/重启 Xray
  - 生成客户端分享链接

### 关键路径与约定

| 项目 | 路径 / 约定 |
|------|-------------|
| Xray 可执行文件 | `/usr/local/bin/xray` (官方 install 脚本默认) |
| Xray 配置目录 | `/usr/local/etc/xray/` |
| Xray 主配置文件 | `/usr/local/etc/xray/config.json` |
| Xray systemd 服务名 | `xray` |
| 面板安装目录 | `/opt/dingtalk-reality-manager` (推荐) |
| 面板 systemd 服务名 | `dingtalk-reality-manager` |
| 数据库位置 | 面板目录下的 `dingtalk_reality.db` |
| Reality 私钥处理 | **绝不存入数据库**。由 Xray 在本机生成并只保存在 config.json 中，面板仅保存公钥用于生成客户端链接 |

### Reality 密钥对处理原则（同机场景）

1. 推荐做法：在添加新 inbound 时，**调用 Xray 本地命令** 或在安装脚本中生成密钥对。
2. 私钥只存在于 `/usr/local/etc/xray/config.json` 的 `realitySettings.privateKey` 字段。
3. 面板数据库的 `nodes` 表只存储 `public_key`（用于生成客户端 VLESS 链接）。
4. 如果用户想手动指定私钥，也支持输入后写入 config。

### 配置生成策略

- 面板负责生成**完整**的 `config.json`（包含 log、api、stats、routing、inbounds、outbounds）。
- 支持在一个 Xray 实例内配置**多个 Reality inbound**（通过不同 port + shortId 区分）。
- 旧的「只生成 inbound 片段」模式逐步废弃。

### 服务控制方式

- 使用 `systemctl` 控制 Xray：
  - `systemctl status xray`
  - `systemctl start xray`
  - `systemctl stop xray`
  - `systemctl restart xray`
- 面板需要有 sudo 权限执行上述命令（通过配置 sudoers 或以 root 运行面板）。
- 未来可考虑使用 Xray 的 gRPC API 做更细粒度控制（进阶）。

### 数据模型演进方向

当前 `nodes` 表语义会逐步演变为「本机 Xray 的 Inbound 规则」：

- 一个节点 ≈ 一个 inbound
- 支持同一服务器下多个节点（多端口 Reality）
- 后续可能增加 `server` 表（即使当前是单机，也为未来多机预留）

### 安全基线（短期）

- secret_key 后续必须支持环境变量注入（当前写死仅为开发期）
- 生产部署建议配合 Nginx/Caddy 反向代理 + HTTPS
- 面板默认仅监听 127.0.0.1 或通过防火墙限制访问

---

## 并行开发工作流（多人 Agent 协作）

推荐拆分为以下并行轨道：

1. **安装部署轨道**（任务 2 + 6）
2. **运行时控制轨道**（任务 1）
3. **配置与密钥轨道**（任务 3 + 4）
4. **前端体验轨道**（横跨 1、3）

每个轨道由独立 Agent 负责，产出可独立 review 的代码。

## 下一步行动

- 完成本架构文档后，立即启动 3 个子 Agent 并行开发最高优先级功能。
- 所有修改必须兼容现有用户数据（平滑迁移）。
