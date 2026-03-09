#!/bin/bash
# =============================================================
#  remote-browser-setup.sh
#  一键在 Linux 服务器上部署可公网访问的远程浏览器
#
#  支持系统: CentOS 7/8/9 (Stream), Ubuntu 18+, Debian 10+
#  用法:
#    bash setup.sh
#    bash setup.sh --port 1004 --url https://youtube.com
#    bash setup.sh --port 1004 --url https://youtube.com --ip 1.2.3.4
# =============================================================

set -e

# ── 参数 ──────────────────────────────────────────────────────
PORT=1004
OPEN_URL=""
PUBLIC_IP=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --port) PORT="$2";      shift 2 ;;
    --url)  OPEN_URL="$2";  shift 2 ;;
    --ip)   PUBLIC_IP="$2"; shift 2 ;;
    *) shift ;;
  esac
done

# ── 颜色 ──────────────────────────────────────────────────────
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()    { echo -e "${GREEN}[OK]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[!]${NC}  $*"; }
err()     { echo -e "${RED}[ERR]${NC} $*"; }
section() { echo -e "\n${YELLOW}══ $* ══${NC}"; }

# ── 检测系统 ──────────────────────────────────────────────────
OS="unknown"
RHEL_VER=0
if [ -f /etc/redhat-release ]; then
  OS="rhel"
  RHEL_VER=$(rpm -E '%{rhel}' 2>/dev/null || grep -oE '[0-9]+' /etc/redhat-release | head -1 || echo "8")
elif [ -f /etc/debian_version ]; then
  OS="debian"
fi

# ── Step 1: 安装依赖 ──────────────────────────────────────────
section "Step 1/5  安装依赖"

if [ "$OS" = "rhel" ]; then
  PKG_MGR="yum"
  command -v dnf &>/dev/null && PKG_MGR="dnf"

  # 先禁用可能损坏的源（CentOS 9 常见问题）
  if [ "$RHEL_VER" -ge 9 ] 2>/dev/null; then
    dnf config-manager --set-disabled powertools 2>/dev/null || true
    dnf config-manager --set-disabled crb 2>/dev/null || true
    warn "已禁用 powertools/crb（CentOS 9 源问题规避）"
  fi

  # 安装 EPEL
  if ! rpm -q epel-release &>/dev/null; then
    if [ "$RHEL_VER" = "7" ]; then
      yum install -y epel-release || true
    else
      # CentOS 8/9 用直接 RPM URL，更可靠
      $PKG_MGR install -y \
        "https://dl.fedoraproject.org/pub/epel/epel-release-latest-${RHEL_VER}.noarch.rpm" \
        2>/dev/null || $PKG_MGR install -y epel-release 2>/dev/null || true
    fi
  fi
  info "EPEL 已就绪"

  # CentOS 9+：fluxbox 和 chromium 不在官方源，用 openbox + Google Chrome
  if [ "$RHEL_VER" -ge 9 ] 2>/dev/null; then
    warn "CentOS Stream 9 检测到：使用 openbox 替代 fluxbox，Google Chrome 替代 chromium"
    WM_PKG="openbox"
    BROWSER_BIN="google-chrome"

    # 安装 Google Chrome
    if ! command -v google-chrome &>/dev/null; then
      cat > /etc/yum.repos.d/google-chrome.repo << 'REPO'
[google-chrome]
name=google-chrome
baseurl=http://dl.google.com/linux/chrome/rpm/stable/x86_64
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
REPO
      $PKG_MGR install -y google-chrome-stable || warn "Chrome 安装失败，请手动安装"
    fi
  else
    WM_PKG="fluxbox"
    BROWSER_BIN="chromium"
    $PKG_MGR install -y chromium 2>/dev/null || true
  fi

  $PKG_MGR install -y --skip-broken \
    xorg-x11-server-Xvfb "$WM_PKG" x11vnc \
    xdotool ImageMagick python3 python3-pip \
    2>&1 | grep -E "^(Installing|Already|Complete|Nothing)" || true

  # websockify（CentOS 各版本都需要 pip 安装）
  pip3 install websockify 2>/dev/null || pip install websockify 2>/dev/null || true

  # noVNC web 文件
  if [ ! -f /usr/share/novnc/vnc_lite.html ]; then
    mkdir -p /usr/share/novnc
    NOVNC_TMP=$(mktemp -d)
    curl -fsSL https://github.com/novnc/noVNC/archive/refs/tags/v1.4.0.tar.gz \
      | tar -xz -C "$NOVNC_TMP" 2>/dev/null || true
    [ -d "$NOVNC_TMP/noVNC-1.4.0" ] && cp -r "$NOVNC_TMP"/noVNC-1.4.0/* /usr/share/novnc/
    rm -rf "$NOVNC_TMP"
  fi

elif [ "$OS" = "debian" ]; then
  WM_PKG="openbox"
  BROWSER_BIN="google-chrome"
  apt-get update -qq
  apt-get install -y \
    xvfb openbox x11vnc xdotool imagemagick \
    websockify novnc python3 wget 2>&1 | grep -E "^(Setting up|already)" || true

  # Google Chrome for Debian/Ubuntu
  if ! command -v google-chrome &>/dev/null; then
    wget -q -O /tmp/chrome.deb \
      https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
    apt-get install -y /tmp/chrome.deb 2>/dev/null || \
    apt-get install -yf 2>/dev/null || true
  fi

  # noVNC web 文件（fallback）
  if [ ! -f /usr/share/novnc/vnc_lite.html ] && [ ! -f /usr/share/novnc-web/vnc_lite.html ]; then
    mkdir -p /usr/share/novnc
    NOVNC_TMP=$(mktemp -d)
    curl -fsSL https://github.com/novnc/noVNC/archive/refs/tags/v1.4.0.tar.gz \
      | tar -xz -C "$NOVNC_TMP" 2>/dev/null || true
    [ -d "$NOVNC_TMP/noVNC-1.4.0" ] && cp -r "$NOVNC_TMP"/noVNC-1.4.0/* /usr/share/novnc/
    rm -rf "$NOVNC_TMP"
  fi
else
  err "未知系统，请手动安装依赖后重新运行"
  exit 1
fi

# 检查 websockify 是否可用
if ! command -v websockify &>/dev/null; then
  pip3 install websockify 2>/dev/null || true
fi
WEBSOCKIFY_BIN=$(command -v websockify || echo "python3 -m websockify")

info "依赖安装完成（WM: ${WM_PKG}, Browser: ${BROWSER_BIN})"

# ── Step 2: 放行防火墙 ────────────────────────────────────────
section "Step 2/5  配置防火墙"

if command -v iptables &>/dev/null; then
  iptables -C INPUT -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null \
    || iptables -I INPUT 1 -p tcp --dport "$PORT" -j ACCEPT
  info "iptables 已放行端口 $PORT"
fi
if command -v firewall-cmd &>/dev/null; then
  firewall-cmd --permanent --add-port="$PORT/tcp" 2>/dev/null || true
  firewall-cmd --reload 2>/dev/null || true
  info "firewalld 已放行端口 $PORT"
fi

# ── Step 3: 写看门狗脚本 ──────────────────────────────────────
section "Step 3/5  配置自动保活"

WATCHDOG=/usr/local/bin/remote-browser-watchdog.sh

# 检测 Browser bin
DETECTED_BROWSER="google-chrome"
command -v google-chrome &>/dev/null  && DETECTED_BROWSER="google-chrome"
command -v google-chrome-stable &>/dev/null && DETECTED_BROWSER="google-chrome-stable"
command -v chromium &>/dev/null       && DETECTED_BROWSER="chromium"
command -v chromium-browser &>/dev/null && DETECTED_BROWSER="chromium-browser"

# 检测 WM bin
DETECTED_WM="openbox"
command -v openbox &>/dev/null  && DETECTED_WM="openbox"
command -v fluxbox &>/dev/null  && DETECTED_WM="fluxbox"

# 检测 noVNC web root
NOVNC_WEB="/usr/share/novnc"
for d in /usr/share/novnc /usr/share/novnc-web /usr/local/share/novnc; do
  [ -f "$d/vnc_lite.html" ] && NOVNC_WEB="$d" && break
done

cat > "$WATCHDOG" << WATCHDOG_SCRIPT
#!/bin/bash
# 远程浏览器看门狗 — 自动保持所有组件运行
NOVNC_PORT="\${NOVNC_PORT:-$PORT}"
BROWSER_BIN="$DETECTED_BROWSER"
WM_BIN="$DETECTED_WM"
NOVNC_WEB="$NOVNC_WEB"
OPEN_URL="${OPEN_URL}"

while true; do
  # 1. Xvfb 虚拟显示
  if ! pgrep -x Xvfb > /dev/null; then
    Xvfb :1 -screen 0 1280x800x24 &
    sleep 2
    DISPLAY=:1 xsetroot -solid '#1e1e2e' 2>/dev/null || true
  fi

  # 2. 窗口管理器
  if ! pgrep -x "\$WM_BIN" > /dev/null; then
    DISPLAY=:1 "\$WM_BIN" > /dev/null 2>&1 &
    sleep 2
  fi

  # 3. 浏览器（首次启动可带 URL）
  if ! pgrep -f "\$BROWSER_BIN" > /dev/null; then
    START_URL="\${OPEN_URL:-about:blank}"
    DISPLAY=:1 "\$BROWSER_BIN" \
      --no-sandbox --disable-dev-shm-usage --disable-gpu \
      --start-maximized "\$START_URL" > /dev/null 2>&1 &
    sleep 3
  fi

  # 4. x11vnc VNC 服务
  if ! pgrep -x x11vnc > /dev/null; then
    x11vnc -display :1 -nopw -forever -shared \
      -bg -o /var/log/x11vnc.log 2>/dev/null
    sleep 2
  fi

  # 5. websockify noVNC 代理
  if ! ss -tlnp 2>/dev/null | grep -q ":\${NOVNC_PORT}"; then
    nohup websockify --web="\$NOVNC_WEB" "\$NOVNC_PORT" \
      localhost:5900 >> /var/log/novnc.log 2>&1 &
    sleep 2
  fi

  sleep 5
done
WATCHDOG_SCRIPT

chmod +x "$WATCHDOG"
info "看门狗脚本已写入: $WATCHDOG"

# ── Step 4: 注册为系统服务 ────────────────────────────────────
section "Step 4/5  注册系统服务"

if command -v systemctl &>/dev/null; then
  cat > /etc/systemd/system/remote-browser.service << UNIT
[Unit]
Description=Remote Browser (Xvfb + Chrome/Openbox + noVNC)
After=network.target

[Service]
Type=simple
Environment=NOVNC_PORT=$PORT
ExecStart=/usr/local/bin/remote-browser-watchdog.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

  systemctl daemon-reload
  systemctl enable remote-browser
  systemctl restart remote-browser
  info "systemd 服务已启动: remote-browser.service"
else
  NOVNC_PORT=$PORT nohup "$WATCHDOG" > /var/log/remote-browser.log 2>&1 &
  info "看门狗已后台运行 (PID $!)"
fi

# ── Step 5: 等待就绪 ──────────────────────────────────────────
section "Step 5/5  等待服务就绪"

for i in $(seq 1 15); do
  if ss -tlnp 2>/dev/null | grep -q ":$PORT"; then
    info "noVNC 端口 $PORT 已就绪"
    break
  fi
  echo -n "."
  sleep 2
done
echo ""

# 如果指定了 URL 则打开（覆盖 about:blank）
if [ -n "$OPEN_URL" ]; then
  DISPLAY=:1 "$DETECTED_BROWSER" --no-sandbox --disable-dev-shm-usage \
    --disable-gpu "$OPEN_URL" > /dev/null 2>&1 &
  sleep 3
  info "已打开: $OPEN_URL"
fi

# ── 输出结果 ──────────────────────────────────────────────────
if [ -n "$PUBLIC_IP" ]; then
  SERVER_IP="$PUBLIC_IP"
else
  SERVER_IP=$(ip route get 1 2>/dev/null | awk '{print $7; exit}')
  [ -z "$SERVER_IP" ] && SERVER_IP=$(hostname -I | awk '{print $1}')
fi

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   OK  远程浏览器部署成功！                            ║${NC}"
echo -e "${GREEN}╠══════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║${NC}  访问地址:                                            "
echo -e "${GREEN}║${NC}  http://${SERVER_IP}:${PORT}/vnc_lite.html             "
echo -e "${GREEN}║${NC}                                                        "
echo -e "${GREEN}║${NC}  点击 Connect 即可看到远程浏览器桌面                   "
echo -e "${GREEN}║${NC}                                                        "
echo -e "${GREEN}║${NC}  常用命令:                                             "
echo -e "${GREEN}║${NC}  # 截图                                                "
echo -e "${GREEN}║${NC}  DISPLAY=:1 import -window root /tmp/s.jpg             "
echo -e "${GREEN}║${NC}  # 打开网址                                            "
echo -e "${GREEN}║${NC}  DISPLAY=:1 $DETECTED_BROWSER --no-sandbox URL &      "
echo -e "${GREEN}║${NC}  # 服务状态                                            "
echo -e "${GREEN}║${NC}  systemctl status remote-browser                       "
echo -e "${GREEN}╚══════════════════════════════════════════════════════╝${NC}"
