# Remote Browser

一键在 Linux 服务器上部署可公网访问的远程浏览器（noVNC + Xvfb + Google Chrome）。

打开浏览器访问即可远程操控服务器上的 Chrome 浏览器。

## 功能特点

- **一键安装**：一条命令完成全部依赖安装和服务配置
- **开机自启**：通过 systemd 管理，重启后自动恢复
- **看门狗保活**：各组件崩溃后自动重启
- **多系统支持**：CentOS 7/8/9 (Stream)、Ubuntu 18+、Debian 10+
- **自定义端口**：默认 `1004`，支持 `--port` 参数修改
- **自动打开 URL**：支持 `--url` 参数，启动后直接打开指定网页

## 快速安装

```bash
bash <(curl -fsSL https://images-uii41p.vyibc.com/remote-browser-setup.sh)
```

### 自定义参数

```bash
# 指定端口 + 启动后自动打开 YouTube
bash <(curl -fsSL https://images-uii41p.vyibc.com/remote-browser-setup.sh) \
  --port 1004 --url https://youtube.com

# 指定服务器 IP（用于输出正确的访问地址）
bash <(curl -fsSL https://images-uii41p.vyibc.com/remote-browser-setup.sh) \
  --port 1004 --url https://youtube.com --ip 1.2.3.4
```

| 参数 | 说明 | 默认值 |
|------|------|--------|
| `--port` | noVNC 监听端口 | `1004` |
| `--url` | 启动后自动打开的网页 | 无 |
| `--ip` | 输出地址时使用的公网 IP | 自动检测 |

## 访问方式

安装完成后，用浏览器访问：

```
http://YOUR_IP:1004/vnc_lite.html
```

点击 **Connect** 即可看到远程桌面。

## 技术栈

```
用户浏览器
    ↓ WebSocket
websockify (port 1004)
    ↓ VNC 协议
x11vnc (port 5900)
    ↓ X11
Xvfb :1 (虚拟显示)
├── openbox (窗口管理器)
└── google-chrome (浏览器)
```

## 常用命令

```bash
# 服务状态
systemctl status remote-browser

# 重启服务
systemctl restart remote-browser

# 查看日志
journalctl -u remote-browser -n 50

# 截图（查看当前屏幕）
DISPLAY=:1 import -window root /tmp/screenshot.jpg

# 在远程浏览器打开网页
DISPLAY=:1 google-chrome --no-sandbox https://youtube.com &

# 模拟键盘输入
DISPLAY=:1 xdotool type "hello world"

# 移动鼠标并点击
DISPLAY=:1 xdotool mousemove 640 400 click 1
```

## 系统兼容性说明

| 系统 | 窗口管理器 | 浏览器 |
|------|-----------|--------|
| CentOS 7/8 | fluxbox | chromium |
| **CentOS Stream 9** | **openbox** | **google-chrome** |
| Ubuntu / Debian | openbox | google-chrome |

> **CentOS Stream 9 注意**：官方源不提供 `fluxbox` 和 `chromium`，
> setup.sh 会自动检测并改用 `openbox` + Google Chrome。

## 目录结构

```
remote-browser/
├── scripts/
│   └── setup.sh              # 一键安装脚本
├── systemd/
│   └── remote-browser.service  # systemd 服务模板
├── skills/
│   └── start-remote-browser/  # AI Skill（一句话启动）
│       ├── SKILL.md
│       └── agents/openai.yaml
└── README.md
```

## 卸载

```bash
systemctl stop remote-browser
systemctl disable remote-browser
rm /etc/systemd/system/remote-browser.service
rm /usr/local/bin/remote-browser-watchdog.sh
systemctl daemon-reload
```
