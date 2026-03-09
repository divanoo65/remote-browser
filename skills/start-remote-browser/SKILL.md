---
name: start-remote-browser
description: >
  当用户说"启动远程浏览器"、"start remote browser"、"noVNC 启动"、
  "重启远程桌面"、"浏览器服务挂了" 时自动触发。
  一键启动远程浏览器服务。
---

# 一键启动 Remote Browser

**一句话启动远程浏览器（Xvfb + openbox + Chrome + noVNC）。**

## 服务组件

| 组件 | 作用 |
|------|------|
| Xvfb :1 | 虚拟显示器 |
| openbox | 窗口管理器 |
| google-chrome | 浏览器 |
| x11vnc | VNC 服务 (5900) |
| websockify | WebSocket 代理 → noVNC |

## 用法示例

```
启动远程浏览器
start remote browser
noVNC 挂了帮我重启
```

## 手动命令

```bash
# 重启服务
systemctl restart remote-browser

# 查看状态
systemctl status remote-browser

# 查看日志
journalctl -u remote-browser -n 50

# 打开指定网页
DISPLAY=:1 google-chrome --no-sandbox https://youtube.com &
```

## 触发关键词

- "启动远程浏览器"
- "start remote browser"
- "noVNC 启动"
- "重启远程桌面"
- "浏览器服务挂了"
