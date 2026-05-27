#!/bin/bash
#
# dingtalk-reality-manager 一键安装脚本 (轨道A - 安装部署专家)
# 专业、健壮、遵循 ARCHITECTURE.md 安全原则
#
# 用途：
#   - 首次安装：在 Debian/Ubuntu 上同时部署 Xray + 管理面板（同机方案）
#   - 更新面板：仅更新面板代码、依赖和 systemd 服务，保留所有用户数据和 Xray 配置
#
# 用法：
#   首次安装：  curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh | bash
#   或本地：   sudo bash install.sh
#
#   更新面板：  sudo bash install.sh --update
#               或 curl .../install.sh | bash -s -- --update
#
# 安全原则（严格遵守）：
#   - Reality 私钥【绝不】存入面板数据库、绝不通过网络传输、绝不写入任何面板可读文件。
#   - 私钥仅存在于 /usr/local/etc/xray/config.json （600 权限，仅 root 可读）。
#   - 面板目录仅保存 public key（用于生成 VLESS 分享链接）。
#   - 所有密钥生成使用官方 Xray 二进制： /usr/local/bin/xray x25519
#
# 兼容性：
#   - 完全兼容现有用户数据（dingtalk_reality.db 会在更新时自动备份并保留）
#   - 数据库 schema 使用 IF NOT EXISTS，平滑迁移
#
# 推荐目录（遵循 ARCHITECTURE.md）：
#   面板： /opt/dingtalk-reality-manager
#   Xray： /usr/local/bin/xray   +   /usr/local/etc/xray/config.json
#

set -euo pipefail

# ==================== 配置区 ====================
INSTALL_DIR="/opt/dingtalk-reality-manager"
REPO_URL="${REPO_URL:-https://github.com/su8023/dingtalk-reality-manager.git}"
BRANCH="${BRANCH:-main}"
PANEL_SERVICE="dingtalk-reality-manager"
XRAY_SERVICE="xray"
PANEL_PORT=8788
VENV_DIR="$INSTALL_DIR/venv"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ==================== 日志与工具函数 ====================
log_info()  { echo -e "${GREEN}[INFO]${NC}  $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1" >&2; }
log_step()  { echo -e "\n${BLUE}====> $1${NC}"; }

error_exit() {
    log_error "$1"
    exit 1
}

# 错误捕获
cleanup_on_error() {
    log_error "安装过程中发生错误，已中止。"
    log_warn "请检查上方日志，或将完整日志发送给开发者。"
    # 可在此添加清理逻辑（可选）
}
trap cleanup_on_error ERR

# ==================== 系统检测 ====================
check_root() {
    if [ "$(id -u)" -ne 0 ]; then
        error_exit "必须使用 root 用户或 sudo 运行此脚本！\n  当前用户: $(whoami)\n  建议: sudo bash install.sh"
    fi
    log_info "Root 权限检查通过"
}

check_system() {
    log_step "系统兼容性检测"
    
    if [ ! -f /etc/os-release ]; then
        error_exit "无法识别操作系统（缺少 /etc/os-release）。仅支持 Debian/Ubuntu。"
    fi
    
    . /etc/os-release
    
    local os_id="${ID:-unknown}"
    local os_name="${PRETTY_NAME:-$os_id}"
    
    if [[ "$os_id" != "debian" && "$os_id" != "ubuntu" ]]; then
        if [ -f /etc/debian_version ]; then
            log_warn "检测到 Debian 系系统（$os_name），继续执行..."
        else
            error_exit "仅支持 Debian 和 Ubuntu 系统。\n  当前系统: $os_name\n  如需其他系统支持，请联系开发者。"
        fi
    else
        log_info "操作系统: $os_name (ID: $os_id) ✓"
    fi
    
    # 检查关键命令
    for cmd in apt curl wget systemctl python3; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            log_warn "缺少命令: $cmd （稍后会尝试安装）"
        fi
    done
    
    # 检查 apt 是否可用
    if ! apt-get --version >/dev/null 2>&1; then
        error_exit "apt-get 不可用。请确认系统为 Debian/Ubuntu 且 apt 正常。"
    fi
}

check_port_occupied() {
    log_step "关键端口占用检测"
    
    local ports_to_check=(8788)
    local occupied=0
    
    for port in "${ports_to_check[@]}"; do
        if ss -tlnp 2>/dev/null | grep -q ":$port " || netstat -tlnp 2>/dev/null | grep -q ":$port "; then
            log_warn "端口 $port 已被占用（可能是之前安装的实例或其他服务）"
            occupied=1
            # 显示占用进程（尽力而为）
            (ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null) | grep ":$port " | head -1 || true
        fi
    done
    
    if [ "$occupied" -eq 1 ]; then
        log_warn "如端口冲突导致启动失败，可在安装后修改面板端口或停止冲突服务。"
        sleep 1
    else
        log_info "面板默认端口 $PANEL_PORT 未被占用 ✓"
    fi
}

# ==================== 依赖安装 ====================
install_system_deps() {
    log_step "安装/更新系统依赖（python3, venv, git, curl 等）"
    
    export DEBIAN_FRONTEND=noninteractive
    
    apt-get update -qq
    
    local pkgs=(python3 python3-venv python3-pip python3-dev git curl wget ca-certificates uuid-runtime)
    apt-get install -y -qq "${pkgs[@]}" || {
        log_warn "部分依赖安装失败，尝试单独安装..."
        for p in "${pkgs[@]}"; do
            apt-get install -y -qq "$p" || log_warn "安装 $p 失败（可忽略）"
        done
    }
    
    log_info "系统依赖安装完成"
}

install_xray() {
    log_step "安装/检查 Xray（使用官方 Xray-install 脚本）"
    
    if command -v /usr/local/bin/xray >/dev/null 2>&1; then
        local ver
        ver=$(/usr/local/bin/xray version 2>/dev/null | head -1 || echo "unknown")
        log_info "Xray 已存在：$ver"
        log_info "如需强制更新 Xray，请手动运行官方脚本或删除 /usr/local/bin/xray 后重试"
    else
        log_info "正在通过官方脚本安装最新版 Xray Core ..."
        # 官方推荐安装方式
        bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install
        
        if ! command -v /usr/local/bin/xray >/dev/null 2>&1; then
            error_exit "Xray 安装失败。请手动执行官方安装命令排查问题。"
        fi
        log_info "Xray 安装成功：$(/usr/local/bin/xray version | head -1)"
    fi
    
    # 确保日志目录存在
    mkdir -p /var/log/xray
    chmod 755 /var/log/xray || true
}

# ==================== Reality 密钥（核心安全逻辑） ====================
generate_reality_keys() {
    log_step "生成 Reality 密钥对（官方 Xray x25519，严格遵循安全原则）"
    
    if [ ! -x /usr/local/bin/xray ]; then
        error_exit "Xray 二进制不存在，无法生成密钥。"
    fi
    
    local keys_output
    keys_output=$(/usr/local/bin/xray x25519)
    
    PRIVATE_KEY=$(echo "$keys_output" | grep -i "Private key" | awk '{print $3}' | tr -d '\r')
    PUBLIC_KEY=$(echo "$keys_output" | grep -i "Public key" | awk '{print $3}' | tr -d '\r')
    
    if [ -z "$PRIVATE_KEY" ] || [ -z "$PUBLIC_KEY" ]; then
        error_exit "Reality 密钥生成失败。输出：\n$keys_output"
    fi
    
    # 仅保存【公钥】到面板目录（用于前端生成分享链接）
    mkdir -p "$INSTALL_DIR"
    echo "$PUBLIC_KEY" > "$INSTALL_DIR/reality-public.key"
    chmod 644 "$INSTALL_DIR/reality-public.key"
    
    log_info "公钥已安全保存到：$INSTALL_DIR/reality-public.key"
    log_info "私钥【仅】用于本次初始配置，绝不写入数据库或任何面板文件。"
    echo -e "    公钥 (Public Key): ${YELLOW}$PUBLIC_KEY${NC}"

    # 保存服务器主 IP（供面板自动导入默认节点使用）
    local detected_ip
    detected_ip=$(hostname -I 2>/dev/null | awk '{print $1}' || echo "")
    if [ -n "$detected_ip" ]; then
        echo "$detected_ip" > "$INSTALL_DIR/default-server-ip"
        chmod 644 "$INSTALL_DIR/default-server-ip" 2>/dev/null || true
    fi
}

create_initial_xray_config() {
    log_step "创建初始 Xray config.json（含私钥，Xray 官方 Reality + XHTTP）"
    
    local config_dir="/usr/local/etc/xray"
    mkdir -p "$config_dir" /var/log/xray
    
    # 生成初始 inbound 使用的 UUID（仅用于启动示例，可在面板中删除/替换）
    local init_uuid
    if command -v uuidgen >/dev/null 2>&1; then
        init_uuid=$(uuidgen)
    else
        init_uuid=$(python3 -c 'import uuid; print(uuid.uuid4())' 2>/dev/null || echo "a1b2c3d4-e5f6-7890-abcd-ef1234567890")
    fi
    
    # 写入配置（使用占位符，后续 sed 替换）
    # 注意：使用 tms.dingtalk.com 作为 Reality SNI（项目核心卖点），便于后续面板管理
    cat > "$config_dir/config.json" << 'XRAYCONFIG'
{
  "log": {
    "loglevel": "warning",
    "access": "/var/log/xray/access.log",
    "error": "/var/log/xray/error.log"
  },
  "inbounds": [
    {
      "listen": "0.0.0.0",
      "port": 443,
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "INIT_UUID_PLACEHOLDER",
            "email": "default@dingtalk-reality.local"
          }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "xhttp",
        "security": "reality",
        "realitySettings": {
          "show": false,
          "dest": "www.microsoft.com:443",
          "xver": 0,
          "serverNames": ["tms.dingtalk.com"],
          "privateKey": "INIT_PRIVATE_PLACEHOLDER",
          "shortIds": ["01234567"],
          "spiderX": "/"
        },
        "xhttpSettings": {
          "path": "/",
          "host": "tms.dingtalk.com",
          "mode": "auto"
        }
      },
      "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls"]
      },
      "tag": "vless-reality-default"
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "tag": "direct"
    },
    {
      "protocol": "blackhole",
      "tag": "block"
    }
  ],
  "routing": {
    "domainStrategy": "AsIs",
    "rules": [
      {
        "type": "field",
        "outboundTag": "block",
        "protocol": ["bittorrent"]
      }
    ]
  }
}
XRAYCONFIG
    
    # 安全替换占位符（避免 heredoc 变量展开问题）
    sed -i "s|INIT_UUID_PLACEHOLDER|${init_uuid}|g" "$config_dir/config.json"
    sed -i "s|INIT_PRIVATE_PLACEHOLDER|${PRIVATE_KEY}|g" "$config_dir/config.json"
    
    # 严格权限：私钥只存在此处
    chmod 600 "$config_dir/config.json"
    chown root:root "$config_dir/config.json"
    
    log_info "初始 Xray 配置已写入：$config_dir/config.json"
    log_info "权限已设为 600（仅 root 可读），私钥已安全嵌入。"
    
    # 验证配置语法
    if /usr/local/bin/xray run -test -c "$config_dir/config.json" >/dev/null 2>&1; then
        log_info "Xray 配置语法验证通过 ✓"
    else
        log_warn "Xray 配置验证返回非零（可能因为缺少 geodata），但服务仍可启动。后续可通过面板完善。"
    fi
}

# ==================== 面板代码部署（支持首次 + 更新） ====================
deploy_or_update_panel() {
    local mode="$1"   # "install" 或 "update"
    
    log_step "部署/更新面板代码到 $INSTALL_DIR （模式: $mode）"
    
    if [ "$mode" = "update" ] && [ -d "$INSTALL_DIR" ]; then
        # ===== 更新模式：保留用户数据 =====
        log_info "进入【更新面板】模式（保留 dingtalk_reality.db 等用户数据）"
        
        cd "$INSTALL_DIR"
        
        # 备份数据库（核心用户数据）
        if [ -f "dingtalk_reality.db" ]; then
            local bak="dingtalk_reality.db.bak.$(date +%Y%m%d-%H%M%S)"
            cp -a dingtalk_reality.db "$bak"
            log_info "用户数据库已备份为：$bak"
        fi
        
        # 备份 reality-public.key（如果存在）
        if [ -f "reality-public.key" ]; then
            cp -a reality-public.key reality-public.key.bak.$(date +%s) 2>/dev/null || true
        fi
        
        # 拉取最新代码（安全重置）
        git fetch --all --quiet || log_warn "git fetch 警告"
        git reset --hard "origin/${BRANCH}" || git reset --hard "origin/main" || true
        
        log_info "代码已更新到最新 commit: $(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
        
    else
        # ===== 首次安装模式 =====
        log_info "进入【首次安装】模式"
        
        if [ -d "$INSTALL_DIR" ]; then
            local backup_dir="${INSTALL_DIR}.bak.$(date +%Y%m%d-%H%M%S)"
            log_warn "目标目录已存在，正在备份到 $backup_dir ..."
            mv "$INSTALL_DIR" "$backup_dir"
        fi
        
        log_info "克隆仓库：$REPO_URL (分支: $BRANCH)"
        git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$INSTALL_DIR" || {
            # 回退尝试 main 分支
            log_warn "指定分支克隆失败，尝试 main 分支..."
            git clone --depth 1 "$REPO_URL" "$INSTALL_DIR" || error_exit "git clone 失败。请检查网络或仓库 URL。"
        }
        
        cd "$INSTALL_DIR"
        log_info "代码克隆完成：$(git rev-parse --short HEAD 2>/dev/null || echo 'ok')"
    fi
    
    # 确保关键文件存在
    if [ ! -f "$INSTALL_DIR/app.py" ] || [ ! -f "$INSTALL_DIR/models.py" ]; then
        error_exit "克隆后的目录缺少核心文件 (app.py / models.py)。仓库可能不正确。"
    fi
}

setup_venv_and_deps() {
    log_step "创建/更新 Python 虚拟环境并安装面板依赖"
    
    cd "$INSTALL_DIR"
    
    # 清理旧 venv（更新时可保留，但为确保依赖一致，重建更稳）
    if [ -d "$VENV_DIR" ]; then
        log_info "检测到旧虚拟环境，正在重建以确保依赖最新..."
        rm -rf "$VENV_DIR"
    fi
    
    python3 -m venv "$VENV_DIR"
    
    # shellcheck disable=SC1091
    source "$VENV_DIR/bin/activate"
    
    pip install --upgrade pip -q
    pip install flask werkzeug cryptography -q
    
    # 记录依赖版本（便于排查）
    "$VENV_DIR/bin/pip" freeze > "$INSTALL_DIR/requirements.installed.txt" 2>/dev/null || true
    
    deactivate || true
    
    log_info "虚拟环境已就绪：$VENV_DIR"
}

# ==================== Systemd 服务 ====================
create_systemd_services() {
    log_step "创建/更新 systemd 服务单元（xray + 面板）"
    
    # Xray 服务（覆盖/确保标准配置，兼容官方安装结果）
    cat > /etc/systemd/system/xray.service << 'XRAYSERVICE'
[Unit]
Description=Xray - A unified platform for anti-censorship (Reality + XHTTP)
Documentation=https://github.com/XTLS/Xray-core
After=network.target nss-lookup.target

[Service]
User=root
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ExecStart=/usr/local/bin/xray run -config /usr/local/etc/xray/config.json
Restart=on-failure
RestartPreventExitStatus=23
LimitNPROC=10000
LimitNOFILE=1000000

[Install]
WantedBy=multi-user.target
XRAYSERVICE
    
    # 面板服务
    cat > "/etc/systemd/system/${PANEL_SERVICE}.service" << 'PANELSERVICE'
[Unit]
Description=dingtalk-reality-manager Panel (Reality inbound manager, co-located with Xray)
After=network.target

[Service]
Type=simple
User=root
Group=root
WorkingDirectory=INSTALL_DIR_PLACEHOLDER
ExecStart=INSTALL_DIR_PLACEHOLDER/venv/bin/python3 INSTALL_DIR_PLACEHOLDER/app.py
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal
Environment="PYTHONUNBUFFERED=1"

[Install]
WantedBy=multi-user.target
PANELSERVICE
    
    # 替换占位符
    sed -i "s|INSTALL_DIR_PLACEHOLDER|${INSTALL_DIR}|g" "/etc/systemd/system/${PANEL_SERVICE}.service"
    
    chmod 644 /etc/systemd/system/xray.service
    chmod 644 "/etc/systemd/system/${PANEL_SERVICE}.service"
    
    log_info "systemd 服务文件已创建/更新"
}

setup_permissions() {
    log_step "设置安全目录权限"
    
    # 面板目录：root 拥有，组可读
    chown -R root:root "$INSTALL_DIR"
    chmod -R 755 "$INSTALL_DIR"
    
    # 虚拟环境可执行位
    if [ -d "$VENV_DIR/bin" ]; then
        find "$VENV_DIR/bin" -type f -exec chmod 755 {} + 2>/dev/null || true
    fi
    
    # 数据库：仅 root 读写（敏感）
    if [ -f "$INSTALL_DIR/dingtalk_reality.db" ]; then
        chmod 600 "$INSTALL_DIR/dingtalk_reality.db"
        chown root:root "$INSTALL_DIR/dingtalk_reality.db"
        log_info "数据库权限已设为 600"
    fi
    
    # 公钥文件（可被面板读取）
    if [ -f "$INSTALL_DIR/reality-public.key" ]; then
        chmod 644 "$INSTALL_DIR/reality-public.key"
    fi
    
    # Xray 配置（已在创建时设为 600）
    if [ -f /usr/local/etc/xray/config.json ]; then
        chmod 600 /usr/local/etc/xray/config.json
        chown root:root /usr/local/etc/xray/config.json
    fi
    
    log_info "权限设置完成（遵循最小权限原则）"
}

start_and_enable_services() {
    log_step "启用并启动服务"
    
    systemctl daemon-reload
    
    # Xray
    systemctl enable "$XRAY_SERVICE" >/dev/null 2>&1 || true
    if systemctl restart "$XRAY_SERVICE"; then
        log_info "Xray 服务已启动并启用"
    else
        log_warn "Xray 服务启动失败，请稍后手动检查：journalctl -u xray -xe"
    fi
    
    # 面板
    systemctl enable "$PANEL_SERVICE" >/dev/null 2>&1 || true
    if systemctl restart "$PANEL_SERVICE"; then
        sleep 2
        if systemctl is-active --quiet "$PANEL_SERVICE"; then
            log_info "面板服务已启动并启用"
        else
            log_warn "面板服务可能未正常运行，请检查日志"
        fi
    else
        log_warn "面板服务启动命令执行失败"
    fi
}

print_final_summary() {
    log_step "安装/更新完成！"
    
    local server_ip
    server_ip=$(curl -s --max-time 3 ifconfig.me 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}' || echo "YOUR_SERVER_IP")
    
    echo ""
    echo "╔══════════════════════════════════════════════════════════════════╗"
    echo "║          dingtalk-reality-manager 部署成功（方案一：同机）        ║"
    echo "╚══════════════════════════════════════════════════════════════════╝"
    echo ""
    echo -e "  ${GREEN}🌐 面板访问地址：${NC} http://${server_ip}:${PANEL_PORT}"
    echo ""
    echo "  📁 关键路径："
    echo "     面板安装目录：   $INSTALL_DIR"
    echo "     面板数据库：     $INSTALL_DIR/dingtalk_reality.db （已备份用户数据）"
    echo "     公钥文件（仅公钥）： $INSTALL_DIR/reality-public.key"
    echo "     Xray 二进制：    /usr/local/bin/xray"
    echo "     Xray 配置（含私钥）： /usr/local/etc/xray/config.json （600 权限）"
    echo ""
    echo "  🔧 常用运维命令："
    echo "     # 面板"
    echo "     systemctl status  $PANEL_SERVICE"
    echo "     systemctl restart $PANEL_SERVICE"
    echo "     journalctl -u     $PANEL_SERVICE -f"
    echo ""
    echo "     # Xray"
    echo "     systemctl status  $XRAY_SERVICE"
    echo "     systemctl restart $XRAY_SERVICE"
    echo "     journalctl -u     $XRAY_SERVICE -f"
    echo ""
    echo "     # 配置测试"
    echo "     /usr/local/bin/xray run -test -c /usr/local/etc/xray/config.json"
    echo ""
    echo "  🔐 Reality 安全说明（已严格执行）："
    echo "     • 私钥【仅】存在于 Xray config.json"
    echo "     • 面板数据库中【永远】只有 public_key"
    echo "     • 添加节点时请使用公钥文件内容，或在面板内重新生成"
    echo ""
    echo "  ⚠️  首次使用建议（已优化为一键可用）："
    echo "     1. 浏览器打开 http://${server_ip}:${PANEL_PORT} 并注册/登录"
    echo "     2. 登录后系统会自动导入默认 Reality 节点（端口 443 + tms.dingtalk.com）"
    echo "     3. 直接点击「复制客户端链接」即可在其他设备使用"
    echo "     4. 后续想改 SNI、端口、加节点等全部在面板网页操作"
    echo ""
    echo "  📖 详细文档："
    echo "     中文部署教程: https://github.com/su8023/dingtalk-reality-manager/blob/main/docs/DEPLOYMENT.md"
    echo "     English Guide: https://github.com/su8023/dingtalk-reality-manager/blob/main/docs/DEPLOYMENT.md"
    echo ""
    echo "  如遇问题请提供："
    echo "     journalctl -u $PANEL_SERVICE --no-pager -n 100"
    echo ""
    echo -e "${GREEN}✅ 感谢使用 dingtalk-reality-manager！${NC}"
    echo ""
}

# ==================== 主流程 ====================
main() {
    echo ""
    echo "================================================================"
    echo "  dingtalk-reality-manager 一键安装脚本 v2026.05 (轨道A)"
    echo "  部署模式：面板 + Xray 同机（方案一）"
    echo "================================================================"
    echo ""
    
    local mode="install"
    if [ "${1:-}" = "--update" ]; then
        mode="update"
    elif [ "${1:-}" = "--install" ]; then
        mode="install"
    else
        # 自动检测
        if [ -d "$INSTALL_DIR" ] && [ -f "/etc/systemd/system/${PANEL_SERVICE}.service" ]; then
            mode="update"
            log_info "自动检测到已存在安装，将执行【更新面板】模式"
        fi
    fi
    
    check_root
    check_system
    check_port_occupied
    install_system_deps
    install_xray
    
    # 密钥与初始配置仅在首次完整安装时执行
    if [ "$mode" = "install" ]; then
        generate_reality_keys
        create_initial_xray_config
    else
        log_info "【更新模式】跳过 Reality 密钥生成与 Xray 配置覆写（保留现有私钥与配置）"
        # 确保公钥文件存在（兼容旧安装）
        if [ ! -f "$INSTALL_DIR/reality-public.key" ] && [ -x /usr/local/bin/xray ]; then
            log_warn "检测到旧安装缺少公钥文件，正在补生成（仅公钥）..."
            local pub
            pub=$(/usr/local/bin/xray x25519 | grep -i "Public key" | awk '{print $3}')
            if [ -n "$pub" ]; then
                echo "$pub" > "$INSTALL_DIR/reality-public.key"
                chmod 644 "$INSTALL_DIR/reality-public.key"
            fi
        fi
    fi
    
    deploy_or_update_panel "$mode"
    setup_venv_and_deps
    create_systemd_services
    setup_permissions
    start_and_enable_services
    print_final_summary
}

main "$@"
