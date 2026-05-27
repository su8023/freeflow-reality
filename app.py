# app.py
# Reality 节点管理网页工具 - 主应用入口
# 支持用户登录 + Reality 节点管理 + 一键生成 VLESS Reality 分享链接
# serverName 固定为 tms.dingtalk.com + XHTTP 传输

from flask import Flask, render_template, request, redirect, url_for, session, flash, jsonify
from models import (
    init_db, register_user, verify_user, get_user_by_id,
    add_node, get_nodes_by_user, delete_node, 
    generate_vless_reality_link, generate_xray_server_config,
    generate_xray_inbound_config, generate_debian_install_script,
    auto_import_default_node
)
import os

app = Flask(__name__)
app.secret_key = 'dingtalk-reality-manager-secret-key-2026'

# 确保数据库初始化
with app.app_context():
    init_db()


@app.route('/')
def index():
    if 'user_id' in session:
        return redirect(url_for('dashboard'))
    return render_template('login.html')


@app.route('/register', methods=['GET', 'POST'])
def register():
    if request.method == 'POST':
        username = request.form.get('username', '').strip()
        password = request.form.get('password', '')
        confirm_password = request.form.get('confirm_password', '')

        if password != confirm_password:
            flash('两次输入的密码不一致', 'error')
            return render_template('register.html')

        success, message = register_user(username, password)
        if success:
            flash(message, 'success')
            return redirect(url_for('index'))
        else:
            flash(message, 'error')

    return render_template('register.html')


@app.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        username = request.form.get('username', '').strip()
        password = request.form.get('password', '')

        success, user_id = verify_user(username, password)
        if success:
            session['user_id'] = user_id
            session['username'] = username
            flash(f'欢迎回来，{username}！', 'success')
            return redirect(url_for('dashboard'))
        else:
            flash('用户名或密码错误', 'error')

    return render_template('login.html')


@app.route('/logout')
def logout():
    session.clear()
    flash('已成功退出登录', 'success')
    return redirect(url_for('index'))


@app.route('/dashboard')
def dashboard():
    if 'user_id' not in session:
        flash('请先登录', 'error')
        return redirect(url_for('index'))

    user = get_user_by_id(session['user_id'])
    nodes = get_nodes_by_user(session['user_id'])

    # 一键部署极简体验：如果用户还没有节点，尝试自动导入安装时创建的默认节点
    if not nodes:
        try:
            imported, msg = auto_import_default_node(session['user_id'])
            if imported:
                flash("已为你自动导入默认 Reality 节点，直接复制链接即可使用！", "success")
            nodes = get_nodes_by_user(session['user_id'])  # 重新获取
        except Exception as e:
            # 静默失败，不影响正常使用
            pass

    # 为每个节点生成分享链接 + outbound + inbound 配置
    nodes_with_data = []
    for node in nodes:
        vless_link = generate_vless_reality_link(node)
        outbound_config = generate_xray_server_config(node)
        inbound_config = generate_xray_inbound_config(node)
        nodes_with_data.append({
            **dict(node),
            'vless_link': vless_link,
            'outbound_config': outbound_config,
            'inbound_config': inbound_config
        })

    # 生成安装脚本
    install_script = generate_debian_install_script()

    return render_template('dashboard.html', user=user, nodes=nodes_with_data, install_script=install_script)


@app.route('/add_node', methods=['POST'])
def add_node_route():
    if 'user_id' not in session:
        return redirect(url_for('index'))

    name = request.form.get('name', '').strip()
    server = request.form.get('server', '').strip()
    port = request.form.get('port', '').strip()
    uuid_val = request.form.get('uuid', '').strip()
    short_id = request.form.get('short_id', '').strip()
    public_key = request.form.get('public_key', '').strip()

    if not all([name, server, port, uuid_val, public_key]):
        flash('请填写必填字段（名称、服务器、端口、UUID、公钥）', 'error')
        return redirect(url_for('dashboard'))

    try:
        port = int(port)
    except ValueError:
        flash('端口必须是数字', 'error')
        return redirect(url_for('dashboard'))

    success, result = add_node(
        session['user_id'], name, server, port, uuid_val, short_id, public_key
    )

    if success:
        flash('Reality 节点添加成功！', 'success')
    else:
        flash(f'添加失败: {result}', 'error')

    return redirect(url_for('dashboard'))


@app.route('/delete_node/<int:node_id>')
def delete_node_route(node_id):
    if 'user_id' not in session:
        return redirect(url_for('index'))

    success = delete_node(node_id, session['user_id'])
    if success:
        flash('节点已删除', 'success')
    else:
        flash('删除失败或节点不存在', 'error')

    return redirect(url_for('dashboard'))


# ==================== 一键生成接口 ====================

@app.route('/api/generate_uuid')
def api_generate_uuid():
    """生成 UUID"""
    import uuid
    return jsonify({'uuid': str(uuid.uuid4())})


@app.route('/api/generate_reality_keys')
def api_generate_reality_keys():
    """生成 Reality X25519 密钥对，返回公钥"""
    from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey
    from cryptography.hazmat.primitives import serialization

    private_key = X25519PrivateKey.generate()
    public_key = private_key.public_key()

    public_bytes = public_key.public_bytes(
        encoding=serialization.Encoding.Raw,
        format=serialization.PublicFormat.Raw
    )
    public_key_b64 = public_bytes.hex()

    return jsonify({
        'public_key': public_key_b64
    })


@app.route('/api/generate_shortid')
def api_generate_shortid():
    """生成 8 字节 ShortID"""
    import secrets
    short_id = secrets.token_hex(8)[:8]
    return jsonify({'short_id': short_id})


if __name__ == '__main__':
    print("🚀 dingtalk-reality-manager 启动中...")
    print("访问地址: http://0.0.0.0:8788")
    app.run(debug=True, host='0.0.0.0', port=8788)