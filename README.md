# goldcage

在 macOS 或 Windows 上运行独立的 Debian / Xfce 桌面，通过本机浏览器访问。桌面使用独立的数据卷保存文件和浏览器资料，外部 TCP 连接通过指定的 SOCKS5 代理转发。

默认在独立的开发容器中安装 Claude Code，桌面只运行 XFCE、Chrome 和终端窗口。打开终端或点击 **Claude Code** 即可进入开发容器。可在里面用 `sudo` 安装开发工具，项目放在 `~/Workspace`。不需要 Claude 时，将 `WITH_CLAUDE_CODE` 和 `WITH_CLAUDE` 都设为 `0`。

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
| Mac → 桌面 | 在 Mac 复制文字，点进桌面里的目标输入框，点击网页右侧的 **Paste from Mac**，再按 **⌘V**。 |
| 桌面 → 桌面 | 直接使用应用的粘贴快捷键，读取桌面自己的剪贴板。 |

按钮只接受一次粘贴，按 **Esc** 取消，10 秒后自动关闭。Windows 上按钮名为 **Paste from host**，使用 **Ctrl+V**。主机送入的纯文本单次上限 128 KiB，支持 Chrome、XFCE 终端等使用 GTK 3 输入法的应用。目标程序能看到你粘贴给它的文字。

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
| `WITH_CLAUDE` | `0` | 可选的桌面客户端和 Chrome 扩展。开启后这些程序直接使用图形会话，不受开发容器隔离 |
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
- 两个环境只共享项目文件夹 `Workspace`。它在 Linux 数据卷中，开发容器只挂载这一子目录。即使设置了 `DATA_DIR`、`CODE_DIR`、`DESKTOP_DIR`，开发容器也不会挂载这些宿主机路径。
- `.env`、`proxy/sing-box.json` 和 `instances/` 等本机配置已加入 Git 忽略规则。备份和日志也可能含有敏感内容，请勿公开上传。
- 删除本地源码前，请确认自己的安装类型。常规 Docker Desktop 模式需要保留仓库中的 Compose 文件、配置与启动脚本。

## 独立运行脚本

仓库根目录的两个 `.command` 文件在仓库内调用 `mac/start.command` 和 `mac/stop.command`。如果单独复制到桌面，它们会在 `CAGE_HOME` 下查找独立部署，默认目录为 `~/.local/share/goldcage`。

**独立模式适用于已部署好的 Lima 环境。** 两个入口不负责安装 Lima、创建虚拟机或下载镜像。仅复制入口文件无法完成首次部署。

| 组件 | 独立模式约定 |
| --- | --- |
| Mac 本地 | `$CAGE_HOME/bin/limactl`、`$CAGE_HOME/vms/cage` 和 `$CAGE_HOME/mac/` 下的独立脚本 |
| 虚拟机内 | 在 `CAGE_VM_DIR` 指定的目录内运行 Compose，默认 `/opt/goldcage`。需已有镜像和数据卷 |
| 桌面入口 | `DESKTOP_PORT` 与虚拟机发布到本机的端口保持一致。设置 `NO_BROWSER=1` 可跳过打开浏览器 |
| 可选文件同步 | 默认关闭。通过 Mac 进程环境变量 `CAGE_WORKSPACE` 指定本地目录，并使 `DATA_VOLUME` 与虚拟机实际卷名一致 |

文件同步使用 Unison，每 15 秒检查一次。启用前需准备 `$CAGE_HOME/bin/unison`、`$CAGE_HOME/sync/`、数据卷内的 `Workspace` 子目录和虚拟机内的 `local/workspace-sync:1` 镜像。构建文件在 [mac/workspace.Dockerfile](mac/workspace.Dockerfile)，过滤规则见 [mac/workspace.prf](mac/workspace.prf)。**删除会双向同步**，排除的内容包括 `.git`、`.ssh` 和 macOS 扩展属性。文档内部的作者、路径和其他元数据仍可能随文件传输。

文件传输时由接收端按自己的时钟写入修改时间，源文件时间保持不变。为识别同大小、同修改时间的编辑，Unison 比较文件内容，大目录的读取量会增加。同步配置和记录留在 Mac 与独立的同步卷中。文件内嵌的作者、时间等元数据不会被清洗。

## 网络与边界

```text
本机浏览器  →  127.0.0.1:3000  →  relay  →  桌面
桌面 TCP    →  net / sing-box  →  relay  →  SOCKS5 代理
开发 TCP    →  devnet / sing-box  →  relay  →  SOCKS5 代理
各自的 DNS  →  对应网关  →  经同一代理访问 Cloudflare DoH
```

桌面与 `net` 共用没有外部网卡的网络空间，`relay` 通过 Unix 套接字转发连接。代理失效时桌面没有配置直连回退。IPv6 和普通 UDP 被禁用，浏览器使用 WebRTC 限制策略及本地扩展。部分通话、视频和实时协作功能可能不可用。

默认终端通过私有 Unix 套接字进入开发容器。开发容器的 root 可以管理容器内的软件，不能管理网关、修改系统时钟或访问桌面会话、跨机剪贴板、Docker 控制接口和宿主机 SSH。开发程序能读取共享项目、你主动输入的内容，以及自己的虚拟网卡、路由和只读 DNS。可从主机运行 `update` 和 `check` 脚本。

本机入口默认没有单独的访问密码。上述终端隔离范围不包括主机进程、管理员和图形会话中的程序。浏览器启动参数包含 `--no-sandbox`。开启主机目录映射、SSH 或 hostrun 会扩大桌面可访问的范围。容器和虚拟机特征仍可见。

## 检查与许可

```sh
bash tools/check-launchers.sh
bash tools/check-config.sh
```

第一条检查两个 macOS 入口的脚本分发，第二条使用 Docker Compose 和 jq 检查五套地区配置及网络规则。两项检查都不会启动 Claude。

本项目使用 [PolyForm Noncommercial 1.0.0](LICENSE)，仅限许可允许的非商业用途。第三方组件各自遵循其许可。goldcage 与 Anthropic、Google 无隶属关系。
