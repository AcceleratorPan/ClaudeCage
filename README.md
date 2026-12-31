# goldcage

在 macOS 或 Windows 上运行独立的 Debian / Xfce 桌面，通过本机浏览器访问。桌面使用独立的数据卷保存文件和浏览器资料，外部 TCP 连接通过指定的 SOCKS5 代理转发。

默认安装 Claude Desktop 和 Claude Code。双击 **Claude** 打开独立的图形应用，双击 **Claude Code** 或打开终端进入开发容器。两者独立登录，共用项目目录 `~/Workspace`。开发容器内可用 `sudo` 安装工具。

[快速开始](#快速开始) · [跨机复制粘贴](#跨机复制粘贴) · [配置](#配置) · [数据与备份](#数据与备份) · [独立运行脚本](#独立运行脚本) · [技术架构](docs/architecture.md)

## 快速开始

准备 Docker Desktop、支持 Compose v2 的 Docker CLI 和桌面浏览器。建议为 Docker 分配至少 8 GiB 内存。使用启动向导时，准备一个同时支持 SOCKS5 和 HTTP 的混合代理端口。两个协议分开提供时，按下文手动配置。

```sh
git clone https://github.com/AcceleratorPan/ClaudeCage.git goldcage
cd goldcage
```

| 操作 | macOS | Windows |
| --- | --- | --- |
| 启动 | 双击 [Cage 启动.command](Cage%20启动.command) | 双击 [windows/start.bat](windows/start.bat) |
| 访问桌面 | [http://127.0.0.1:3000/](http://127.0.0.1:3000/) | 同左 |
| 手动同步项目 | 双击 [Cage 同步.command](Cage%20同步.command) | 此入口仅适用于 macOS |
| 停止 | 双击 [Cage 关机.command](Cage%20关机.command) | 双击 [windows/stop.bat](windows/stop.bat) |
| 重建镜像 | [mac/rebuild.command](mac/rebuild.command) | [windows/rebuild.bat](windows/rebuild.bat) |

首次启动时，按提示填写代理端口、选择数据目录，然后等待镜像构建完成。选择 Docker 数据卷可避免直接挂载宿主机目录。若 macOS 上通过 ZIP 下载后没有执行权限，可在仓库根目录运行以下命令。

```sh
chmod +x ./*.command mac/*.command mac/*.sh
./"Cage 启动.command"
```

关闭浏览器标签页后，桌面仍在运行。重新访问本机地址即可继续使用。停止脚本会保留已保存的数据。Docker Desktop 模式下，脚本只停止本项目的容器，其他 Docker 项目不受影响。

## 跨机复制粘贴

在浏览器中打开桌面。桌面复制的文字会自动写入主机剪贴板。主机上的复制操作不会改动桌面剪贴板。

| 方向 | 操作 |
| --- | --- |
| 桌面 → Mac | 在桌面应用内正常复制文字，切到 Mac 应用按 **⌘V**。 |
| Mac → 桌面 | 在 Mac 复制链接或文字，点击虚拟机内 Chrome 的地址栏或目标输入框，按 **⌥⌘V**（Option + Command + V）。 |
| Windows → 桌面 | 点击目标输入框，按 **Ctrl + Alt + V**。 |
| 桌面 → 桌面 | 直接使用应用的粘贴快捷键，读取桌面自己的剪贴板。 |

首次使用时，主机浏览器可能会请求读取剪贴板的权限，请允许本机桌面网页访问。每按一次快捷键只读取并发送一次纯文本，单次上限 128 KiB。传输通道不保存副本，不清空主机剪贴板，也不改写虚拟机剪贴板。支持 Chrome、XFCE 终端等使用 GTK 3 输入法的应用。目标程序能看到你粘贴给它的文字。

## 配置

需要自定义端口、地区或认证信息时，首次运行前复制两个模板。已存在的配置请直接编辑，避免覆盖。

```sh
cp -n .env.example .env
cp -n proxy/sing-box.json.example proxy/sing-box.json
chmod 600 .env proxy/sing-box.json
```

### 构建与运行使用不同的代理设置

- **构建阶段**使用 `.env` 的 `PROXY_URL`。填写构建环境可访问的 HTTP 代理地址。无需代理下载软件包时可留空。
- **运行阶段**使用 `proxy/sing-box.json` 中的 `outbounds[0]`。本机服务填写 `host.docker.internal`，远程服务填写代理服务器的 IPv4 地址。`server_port` 为 SOCKS5 端口。需要认证时，在同一对象中添加 `username` 和 `password` 字段。代理出口 IP 和接入地址可能不同。
- 使用远程代理时，不要把账号、密码或实际地址写进示例文件。更换代理后，在仓库根目录执行 `docker compose up -d --force-recreate`，让转发容器和网关重新读取配置。请先保存工作。

### 主要选项

| 变量 | 默认值 | 作用 |
| --- | --- | --- |
| `WITH_CLAUDE_CODE` | `1` | 在开发容器首次启动时安装命令行版。旧配置缺少此项时沿用原来的 `WITH_CLAUDE` 值 |
| `WITH_CLAUDE` | `1` | 安装官方 Claude Desktop，在独立容器中运行，不强制安装 Claude in Chrome 扩展 |
| `BOX_REGION` | `los_angeles` | 选择镜像的地区配置 |
| `BOX_HOSTNAME` | 留空 | 启动向导自动生成。手动使用 Compose 时需填写，例如 `desktop` |
| `DESKTOP_PORT` | `3000` | 仅绑定宿主机 IPv4 回环地址的桌面端口 |
| `DATA_VOLUME` | `desktop_config` | 持久化用户目录的外部卷 |
| `BOX_SCALE` | `2` | 高分屏缩放，普通屏幕可改成 `1` |
| `MEM_LIMIT` | `6g` | 桌面容器内存上限 |
| `HOST_SSH_PORT` | `0` | 默认关闭到宿主机的 SSH 转发 |

### 地区配置

| `BOX_REGION` | 时区 | 首选语言 | 输入方式 | 单位 |
| --- | --- | --- | --- | --- |
| `los_angeles` | America/Los_Angeles | 美式英语 | 美式键盘 | 美制 |
| `new_york` | America/New_York | 美式英语 | 美式键盘 | 美制 |
| `singapore` | Asia/Singapore | 美式英语，浏览器保留新加坡英语和中文 | 美式键盘、拼音 | 公制 |
| `tokyo` | Asia/Tokyo | 美式英语，浏览器保留日语 | 美式键盘、Mozc、日文键盘 | 公制 |
| `seoul` | Asia/Seoul | 美式英语，浏览器保留韩语 | 美式键盘、Hangul | 公制 |

所有地区的系统、桌面和浏览器都优先使用英文，启动时使用美式英文键盘。在东京、首尔和新加坡，按 **Ctrl + 空格** 可切换英文和当地输入法。时区、货币、度量和纸张按地区设置。修改 `BOX_REGION` 或 `WITH_CLAUDE` 后需重建镜像。

### 手动运行 Compose

先配置两个本地文件，填写 `BOX_HOSTNAME`。下方卷名应与 `DATA_VOLUME` 一致。macOS 和 Windows 的启动向导还会按需启用 `compose.dmi.yaml`，直接运行 Compose 不包含这一步。

```sh
docker volume create desktop_config
docker volume create desktop_config-dev
docker compose build
docker compose up -d --no-build
docker compose ps
```

停止时运行 `docker compose stop`。macOS 需要多套桌面时，可使用 `mac/new-instance.command` 创建独立的端口、数据卷和代理配置。

## 数据与备份

- 桌面主目录为 `/config`，开发主目录为 `/home/dev`。开发主目录、Claude Code 和登录状态保存在 `DATA_VOLUME` 同名加 `-dev` 的外部卷。旧账号的文件留在原处。通过 sudo 安装的系统软件在重启后保留，重建开发容器后需要重新安装。
- 桌面版的主目录使用 Linux 数据卷中的 `.app` 子目录。三个环境共享项目目录 `Workspace`。即使设置了 `DATA_DIR`、`CODE_DIR`、`DESKTOP_DIR`，应用和开发容器也不会挂载这些宿主机路径。
- `.env`、`proxy/sing-box.json` 和 `instances/` 等本机配置已加入 Git 忽略规则。备份和日志也可能含有敏感内容，请勿公开上传。
- 删除本地源码前，请确认自己的安装类型。常规 Docker Desktop 模式需要保留仓库中的 Compose 文件、配置与启动脚本。

## 独立运行脚本

仓库内的启动、关机和同步入口调用 `mac/` 下对应脚本。单独复制到仓库之外时，入口在 `CAGE_HOME` 下查找独立部署，默认目录为 `~/.local/share/goldcage`。

**独立模式适用于已部署好的 Lima 环境。** 首次部署需要准备 Lima、虚拟机和镜像。

| 组件 | 独立模式约定 |
| --- | --- |
| Mac 本地 | `$CAGE_HOME/bin/limactl`、`$CAGE_HOME/vms/cage` 和 `$CAGE_HOME/mac/` 下的独立脚本 |
| 虚拟机内 | 在 `CAGE_VM_DIR` 指定的目录内运行 Compose，默认 `/opt/goldcage`。需已有镜像和数据卷 |
| 桌面入口 | `DESKTOP_PORT` 与虚拟机发布到本机的端口保持一致。设置 `NO_BROWSER=1` 可跳过打开浏览器 |
| 文件同步 | Mac 默认目录为 `~/Downloads/claude-workspace`，可用 `CAGE_WORKSPACE` 指定。脚本从实例配置读取数据卷名 |

### 手动同步 Workspace

启动后双击 **Cage 同步.command** 做一次双向同步。开机、关机和空闲时不扫描目录。Unison 会读取文件内容，可识别大小和修改时间均未变的编辑。大目录同步可能需要一些时间。**删除会双向同步**，内容冲突会跳过并保留两端版本。过滤规则见 [mac/workspace.prf](mac/workspace.prf)。

保留文件的实际修改时刻。上海 12:45 保存、半小时后同步，东京仍显示 13:45。旧版 Lima 实例首次手动同步会逐字节比对旧副本，只校正内容相同的普通文件的修改时间。文件内部的作者、路径、时间等元数据保持原样。

Docker Desktop 模式首次执行时构建[离线同步镜像](mac/workspace.Dockerfile)。独立模式需要 `$CAGE_HOME/bin/unison` 和虚拟机内的 `local/workspace-sync:1` 镜像。两种模式都将同步状态保存在工作区之外。

## 网络与边界

```text
本机浏览器  →  127.0.0.1:3000  →  relay  →  桌面
桌面 TCP    →  net / sing-box  →  relay  →  SOCKS5 代理
应用 TCP    →  appnet / sing-box  →  relay  →  SOCKS5 代理
开发 TCP    →  devnet / sing-box  →  relay  →  SOCKS5 代理
各自的 DNS  →  对应网关  →  经同一代理访问 Cloudflare DoH
```

桌面与 `net` 共用没有外部网卡的网络空间，`relay` 通过 Unix 套接字转发连接。代理失效时桌面没有配置直连回退。IPv6 和普通 UDP 被禁用，浏览器使用 WebRTC 限制策略及本地扩展。部分通话、视频和实时协作功能可能不可用。

默认终端通过私有 Unix 套接字进入开发容器。开发容器的 root 可以管理容器内的软件，不能管理网关、修改系统时钟或访问桌面会话、跨机剪贴板、Docker 控制接口和宿主机 SSH。开发程序能读取共享项目、你主动输入的内容，以及自己的虚拟网卡、路由和只读 DNS。可从主机运行 `update` 和 `check` 脚本。

Claude Desktop 只能连接自己的嵌套显示服务，可以读写虚拟桌面的文本剪贴板。它没有主机剪贴板读取接口。用户明确粘贴给应用的文字和共享项目对应用可见。Chrome 和 Claude Desktop 使用 `--no-sandbox`。本机入口默认没有单独的访问密码。开启主机目录映射、SSH 或 hostrun 会扩大桌面可访问的范围。容器和虚拟机特征仍可见。

## 检查与许可

```sh
bash tools/check-launchers.sh
bash tools/check-config.sh
```

第一条检查三个 macOS 入口的脚本分发，第二条使用 Docker Compose 和 jq 检查五套地区配置及网络规则。两项检查都不会启动 Claude。

本项目使用 [PolyForm Noncommercial 1.0.0](LICENSE)，仅限许可允许的非商业用途。第三方组件各自遵循其许可。goldcage 与 Anthropic、Google 无隶属关系。
