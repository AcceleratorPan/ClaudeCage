# goldcage 技术架构

这份文档说明 goldcage 由哪些部分组成、每一层怎么隔离、数据和流量怎么走，以及目前已知的限制。部署步骤见 [README](../README.md)。

## 1. 设计目标

- **把 Claude 关进一个干净的桌面。** Claude 桌面版、Claude Code、Chrome 都运行在 Docker 容器里的 Linux 桌面中，用户在本机浏览器里操作这个桌面。
- **环境统一、可预测。** 时区、语言、浏览器语言、网络出口在容器里固定下来，不随宿主机变化。
- **网络只走代理。** 容器的全部流量都经宿主机的代理出去，代理断了就断网，不会退回直连。
- **重活交回宿主机（可选）。** 开启 `hostrun` 后，Claude 可以把编译、转码等重任务交给宿主机执行（"大脑在容器，身体在宿主机"）。这一项会改变隔离边界，见第 9 节。

## 2. 总体结构

```
宿主机（macOS / Windows）
 ├─ 浏览器 ──► http://127.0.0.1:3000（Selkies 网页客户端）
 ├─ 代理软件：SOCKS5 端口（例如 7890）
 ├─ 远程登录 sshd（仅开启 hostrun 时使用）
 └─ Docker Desktop 的 Linux 虚拟机
     ├─ relay 容器（只发布 127.0.0.1:3000，出站到指定代理和可选 SSH 端口）
     │    ↕ Unix 套接字，独立于桌面文件系统
     ├─ net 容器（network_mode: none，持有 NET_ADMIN 和 /dev/net/tun）
     └─ desktop 容器（goldcage-desktop，本仓库构建）
          network_mode: service:net（共用 net 的网络，自己没有网卡，也没有网络权限）
          Selkies → Xvfb :1 → XFCE → Claude 桌面版 / Chrome / Claude Code
          /config                          ← 数据卷（DATA_VOLUME，每套一个）
          /skills、/workspace/{Desktop,Downloads,code} ← 宿主机目录（可选，可读写）
```

### 组成部分

| 部分 | 来源 | 作用 |
|---|---|---|
| `ghcr.io/sagernet/sing-box` | 基于 v1.14.10 构建 | `net` 和 `relay` 共用网关镜像 |
| `lscr.io/linuxserver/webtop:debian-xfce` | 直接拉取 | 底座：Debian + XFCE + Selkies，只用来构建，不直接运行 |
| `goldcage-desktop` | `desktop/Dockerfile` 本地构建 | `desktop` 容器：在底座上加装 Claude 桌面版、Chrome、字体、脚本、keysync |
| 数据卷（`DATA_VOLUME`，新安装默认 `desktop_config`） | `docker volume create` | 挂在 `/config`：登录状态、Chrome 资料、Claude Code、SSH 密钥、身份文件（`.machine-id`、`.identity`） |
| `proxy/sing-box.json` | 由 `.example` 复制 | 网关配置：上游代理地址、端口和凭据 |
| `.env` | 由 `.env.example` 复制 | 端口、内存上限、缩放倍率、共享目录、地区和 SSH 端口 |

## 3. 网络层

**出口隔离**。桌面共享 `net` 的无外部网卡网络命名空间，去掉了 NET_RAW，无法设置代理专用的 socket mark。`net` 管理 TUN 和本地转发。`relay` 单独接入 Docker 网桥，只有它能连接指定上游和可选的宿主机 SSH 端口。两侧用项目独立的 Unix 套接字连接，desktop 不挂载套接字卷。

- TCP 由 `tun0` 交给 sing-box，再经仅允许打标连接的回环端口、Unix 套接字和 relay 送到 SOCKS5。策略固定在 `proxy/gateway.json`，旧配置不能覆盖路由或 DNS。
- 普通 DNS（TCP/UDP 53）统一送往 Cloudflare DoH，经同一 SOCKS5 转发。其他 UDP、私网目标、常用 STUN/TURN 端口、853 和 IPv6 禁用。应用自行发起的 HTTPS 加密解析仍受代理限制，其内容无法由网关识别。
- 本机浏览器通过回环端口访问桌面。仅配置非零 `HOST_SSH_PORT` 时，容器内 `127.0.0.1:2222` 转发到宿主机相应端口。默认没有 SSH 转发。
- sing-box 进程退出时没有备用路由，网关在原命名空间内重新启动它。手动重启用 `docker compose restart net`，让 desktop 随之重启。不要单独用 Docker 重启 net。
- 运行时隔离不控制宿主机代理的最终分流，也不覆盖宿主机执行的命令。镜像构建中的 apt 和 curl 使用 HTTP 代理参数 `PROXY_URL`，拉取镜像由 Docker 自身负责。

## 4. 环境与身份层

| 项目 | 做法 | 位置 |
|---|---|---|
| 时区 / 语言 | `BOX_REGION` 选择镜像目标，配置 locale 和时区 | `Dockerfile`、`box-region`、`05-locale-proxy` |
| machine-id | 每台安装首次启动随机生成，存为 `/config/.machine-id`，每次启动复制到 `/etc/machine-id` | `10-identity` |
| 主机名 | 启动脚本首次运行时随机生成（常见英文名加常见后缀，例如 `maya-desktop`），写进 env 文件的 `BOX_HOSTNAME`，之后不再变。容器没有改主机名的权限，所以必须在宿主机上、容器创建前定下来 | `mac/lib-instance.sh`、`compose.yaml` |
| 硬件身份 | 容器首次启动时，从常见商用机型（Dell OptiPlex、联想 ThinkCentre、惠普 EliteDesk / ProDesk、华硕 PN 等）里随机选一款，按该厂商真实的格式生成序列号，UUID 随机，存进 `/config/.identity`（仅 root 可读），之后每次启动沿用 | `10-identity` |
| DMI 覆盖 | 只有 Docker 虚拟机提供 DMI 时才用到：启动脚本检测到后启用 `compose.dmi.yaml`，用 tmpfs 盖住 `/sys/devices/virtual/dmi/id`，写入上面那套硬件身份。Docker Desktop for Mac 的虚拟机没有 DMI，这一层不起作用 | `compose.dmi.yaml`、`10-identity` |
| 会话环境变量 | 桌面会话启动前，清掉容器配置、Selkies 画面参数和底座内部变量（`SELKIES_*`、`TITLE`、`LSIO_*`、`S6_*` 等），并从 PATH 去掉底座内部目录。身份信息和宿主机路径根本不再通过环境变量传进容器 | `desktop/root/defaults/startwm.sh` |
| 卷名与占位目录 | 卷名会出现在 `/proc/self/mountinfo` 里，新安装用通用名字；未设置的共享目录挂空的命名卷（`scratch-*`），不挂宿主机路径 | `compose.yaml` |
| 网页标题 | `UI_TITLE`（默认 `Desktop`），也是 Chrome"安装为应用"时的默认名字。它也会出现在 Selkies 进程的环境里，所以默认不用项目名；安装时可以在 Chrome 的对话框里改名 | `compose.yaml` |
| 硬件可见性 | 容器看到的是 Docker 虚拟机：CPU 没有型号，核数和内存是虚拟机分配的；没有 Wi‑Fi、蓝牙设备 | Docker Desktop |
| Chrome 语言与同步 | 所有地区均以英文为首选语言，启动时更新托管策略和已有配置文件，禁用偏好同步 | `box-browser` |
| 输入法 | 默认美式英文键盘。keysync 在东京、首尔和新加坡把常规输入交给 Fcitx5，可切换当地输入法 | `30-user-setup`、`im-keysync.c` |

**为什么这样随机。** 代码一开源，所有人都知道默认值和生成规则。所以要求是三条：
- **每台都不一样**：不能所有安装共用一套固定值，那样等于给所有用户打了同一个标签；
- **每个值都像真的**：不用 `box-3f9a` 这类一眼可识别的格式，取值范围要足够大，不能窄到让范围本身成为特征；
- **同一台永远不变**：每次启动都换反而可疑，还会被当成新设备。

旧安装的 env 文件里如果写的是明确的值，保持不变；如果还是旧版本的固定默认值（例如主机名 `debian-desktop`），下次启动时会换成随机生成的值。

`box-check`（在容器里以 root 运行）会把以上各项逐一查一遍：DMI、网卡与 MAC、硬件设备、挂载路径里有没有真实用户名、权限、时间与地区、网络与代理连通。第 8 部分"身份与特征"会检查主机名、硬件身份、卷名、网页标题、会话环境变量，以及有没有带项目名的文件，发现开源后人人都知道的默认值时直接报警。

## 5. 权限层

- desktop 不是特权容器，没有挂载 `docker.sock`，也没有直通任何设备。
- XFCE 与终端窗口属于图形账号 `abc`。默认 shell 和 Claude Code 由 `box-shell` 切换到 `terminal`，清除显示、会话总线等环境变量，并开启 `no_new_privs`。该账号没有 sudo 权限，不能读取图形会话授权文件。项目目录 `Workspace` 使用文件 ACL 共享。
- 图形账号的 sudo 仅允许启动隔离 shell 和执行固定的更新脚本。桌面容器没有 `SYS_ADMIN`、`NET_ADMIN` 或 `NET_RAW`。代理配置不挂入桌面，含凭据的 `/run/gateway.json` 仅限网关内的 root 读取。
- 使用 Docker 默认的 seccomp 规则。
- 内存上限由 `MEM_LIMIT` 控制（建议设为 Docker 虚拟机内存减 2 GB），`/dev/shm` 为 2 GB。

## 6. 桌面与串流层（Selkies）

- 底座镜像用 [Selkies](https://github.com/selkies-project) 把桌面串流到浏览器：`Xvfb :1` 上运行 XFCE，Selkies 抓取画面，用 x264 编码（4:4:4、60 帧、多线程），通过 WebSocket 推给浏览器；键盘鼠标事件反方向送回，用 XTEST 注入 X。
- 画面参数都在 `compose.yaml` 里，以 `SELKIES_*` 开头。`BOX_SCALE=2` 时，桌面按 2 倍 HiDPI 渲染，适合 Retina 屏。
- **固定像素密度**：Selkies 的网页客户端默认用"浏览器窗口尺寸 × 显示器像素密度"作为远程分辨率。浏览器在 Retina 屏（密度 2）和普通屏（密度 1）之间拖动时，分辨率会在 3024×1820 和 1512×910 之间来回跳；桌面程序的缩放倍率是固定的，所以界面会忽大忽小，分辨率变大后旧窗口也不会跟着变，多出来的区域是黑的。现在的做法是：
  - 网页在加载时固定设备像素比，容器启动脚本 `40-display` 根据 `GDK_SCALE` 写入倍率。
  - 结果是窗口无论放在哪块屏上，远程分辨率都一样，界面大小一致；普通屏上画面按 2 倍分辨率渲染再缩小显示。实测：像素密度 1 和 2 的浏览器请求的分辨率相同。
- 端口：Selkies 在容器里监听 3000（HTTP）和 3001（HTTPS），只有 3000 经 `relay` 容器发布到宿主机的 `127.0.0.1`。
- 访问地址：网页客户端解码画面要用浏览器的 WebCodecs，它只在"安全上下文"里可用。所以用 HTTP 访问时，只能用 `http://127.0.0.1:3000` 或 `http://localhost:3000`；换成局域网 IP 或其他主机名，页面会提示需要 HTTPS。
- 桌面串流使用 WebSocket，关闭 Selkies 命令通道。剪贴板设为单向输出。默认无需登录。

### 跨机文本通道

`net` 中的 HAProxy 复用现有 Unix 套接字。它将 `/text/insert` 转发给桌面回环地址上的 `box-text`，其余流量交给 Selkies。网关用 nftables 限制本地到 3000、3001、3002 端口的连接，仅放行 HAProxy 的用户 ID。

- 主机送入文字时，网页在用户点击按钮后只接受一次原生粘贴事件。`box-text` 根据焦点窗口的进程号连接 keysync。两端通过 Linux 的 `SCM_CREDENTIALS` 核对账号，发送前再核对目标进程号。文字直接提交给应用，不写入 X11 的 CLIPBOARD 或 PRIMARY。
- 反向复用 Selkies 的 `out` 模式。桌面复制时，网页把内容写入主机剪贴板，无需额外的复制接口。操作见[跨机复制粘贴](../README.md#跨机复制粘贴)。

## 7. 输入链路与 keysync

1. 宿主机输入法组好字。Selkies 网页客户端先把拼音字母逐个发到桌面，再发退格删掉，最后发汉字。
2. 键盘布局里没有汉字。Selkies 从约 15 个空闲 X 键码里挑一个，临时绑成这个汉字，约 26 ms 后按下。
3. 应用通过 GTK 输入法上下文把按键翻译成文字。

应用主线程卡顿时，第 3 步会用到过期的键码表，造成错字或丢字。镜像内置的 GTK 输入法模块 **keysync**（`desktop/keysync/im-keysync.c`，`ENV GTK_IM_MODULE=keysync`）会在每次按键时向 X 服务器查询当前的绑定，从而消除错字。卡顿还会让 Chrome 把轮换中的某个键码一直认成 Meta 键，绑在它上面的字每次都丢；keysync 把这类字推迟到键抬起后再提交，测试台里不再丢字。详见 [input-drop.md](input-drop.md)，复现工具在 `tools/input-repro/`。

## 8. 应用层

| 应用 | 安装方式 | 说明 |
|---|---|---|
| Claude 桌面版 | 官方 apt 源，构建时校验签名指纹 | 启动参数 `--password-store=gnome-libsecret`，登录令牌存在空密码的 GNOME 钥匙环里（自启动时解锁） |
| Claude Code | 首次启动时，以 `terminal` 身份装进 `/config/.terminal/.local` | 启动器使用隔离终端，不自动连接 Chrome |
| Google Chrome | 官方 apt 源（arm64 没有官方包时退回 Chromium） | 托管策略强制安装 Claude in Chrome 插件；启动参数 `--password-store=basic` |
| Claude Duet | Chrome `--app` 方式打开 `https://claude.ai/duet` | 只是一个启动器 |

所有启动器由 `box-launchers` 生成，写在 `/config/.local/share/applications` 和桌面上，系统包升级不会覆盖。Chrome 和 Claude 桌面版都带 `--no-sandbox` 启动，因为 Docker 默认的 seccomp 规则不允许它们自带的沙箱创建 user namespace。见第 10 节。

## 9. 宿主机通道（hostrun，可选）

默认不开启。开启方法见 README 的"可选进阶"一节。

- 在普通终端运行 `box-hostrun-setup --host-user <宿主机用户名>` 会在 `~/.ssh` 生成 SSH 密钥。把公钥加入宿主机的 `~/.ssh/authorized_keys` 后再次运行，`setup-host.sh` 会在宿主机上完成以下操作。
  - 安装 tmux；
  - 在 `~/.zshenv` 里设置 PATH，不复制其他导出变量；
  - 建好任务日志目录；
  - 可选：安装一个登录后启动的 LaunchAgent，让任务能读钥匙串。
- **执行**：`hostrun <命令>` 把容器里的当前目录换算成宿主机路径（按 `/workspace/*`、`/skills` 的对应关系），经 SSH 在宿主机上一个独立的 tmux 服务（`tmux -L vmjobs`）里运行。前台模式跟着输出看；本地中断后，任务在宿主机上继续，可以用 `--ls`、`--attach`、`--kill` 管理。`-d` 在后台运行。
- 默认不写入全局指令，启动时备份并移除旧的 hostrun 自动指令段和内置 skill。
- **skill 共享**：宿主机的 skill 库挂在 `/skills`，`hostrun --sync` 把它们链接进 `~/.claude/skills/`。

## 10. 安全模型与已知限制

goldcage 防的是：Claude 和它打开的网页通过常见途径读到宿主机的硬件、网络和地区特征。它**不是**防御恶意代码的沙箱。下面几处边界需要使用者心里有数：

1. **hostrun 权限**。启用 SSH 并授权密钥后，容器可用宿主机用户的权限读文件和联网。新密钥示例禁用端口转发，仍允许执行命令。共享目录的文件及路径也可能包含个人信息。
2. **本机桌面访问**。端口仅绑定回环地址，本机程序仍能访问。可设置 `CUSTOM_USER` 和 `PASSWORD` 开启认证。
3. **浏览器沙箱是关着的**（`--no-sandbox`）。浏览器和 Claude 桌面版使用图形账号，可以访问桌面剪贴板。普通终端的权限隔离不覆盖这些程序。
4. **中文输入丢字只在测试台里验证过。** keysync 在测试台（Google Chrome）里已经做到 0 丢字，Claude 桌面版（Electron）上的效果要靠日常使用确认，见第 7 节。
5. **网络切换**。上游不可用时新连接失败，恢复后可重连。外部代理的 DIRECT 分流、代理保持在线的切网和 SSH 远程执行超出网关的控制范围。
6. **底座镜像没有固定版本**（`debian-xfce` 标签会变）。每次构建可能拿到新的 Selkies 和底座，行为可能随之变化。
7. **不会自动更新。** 启动时不检查镜像，容器里也不自动升级 Claude 桌面版和 Chrome，只有你在桌面点「Update Claude」或运行 `update` 脚本时才升级。这样的升级装在容器层里，重建容器（例如运行 `rebuild`）后会回到镜像里的版本，要再点一次。
8. **Windows 脚本只管理默认实例**，多开请用命令行。macOS（Apple 芯片）是主要测试平台，Windows 脚本在 Windows 11 上实测过。
9. **有些特征去不掉。** 容器毕竟是 Docker 里的远程桌面：Docker Desktop 的 `linuxkit` 内核、linuxserver 底座的用户名 `abc` 和 `HOME=/config`、Xvfb 和 Selkies 进程、软件渲染的 WebGL，这些都看得出来。它们说明的是"这是 Docker 里的远程桌面"，而不能单独指向 goldcage。另外，项目开源后，镜像里的脚本名（`box-*`、`hostrun`）谁都知道，主动翻文件系统的程序总能认出来。去特征化的目标是：遥测常收集的标识（主机名、machine-id、硬件身份、环境变量、卷名）每台随机、不带项目名，而不是让容器和真机无法区分。
10. **旧安装的数据卷名还是 `claudebox-home`**，会出现在挂载信息里。想改名需要迁移数据：停止这套 → 新建一个通用名字的卷并把数据复制过去 → 在 env 文件里设置 `DATA_VOLUME` → 启动。`box-check` 会对此报警。

## 11. 启动与运维流程

**容器启动顺序**（linuxserver 的 s6 初始化）：
1. `05-locale-proxy`：锁定时区和语言；
2. `10-identity`：生成或恢复 machine-id 和硬件身份（`/config/.identity`），有 DMI 时写入覆盖层；
3. `30-user-setup`：配置 sudo，首次安装 Claude Code（只在数据卷里还没有时），生成启动器、自启动项和 HiDPI 设置，修正 Chrome 语言；
4. Selkies 启动 `Xvfb :1` 和 XFCE。XFCE 自启动项负责解锁钥匙环、标记启动器为可信、预占几个特殊键码，以及在屏幕尺寸跟着浏览器窗口变化后让桌面按新尺寸重画（`desktop-resize-watch`）。

启动时不运行 `box-update`，也没有定时升级；升级只由用户触发，见上文第 10 节第 7 条。

**宿主机脚本**（`mac/`、`windows/`）：

| 脚本 | 作用 |
|---|---|
| `start` | 首次运行时从模板生成 `.env` 和 `sing-box.json`，并询问代理（本机代理只填端口，局域网代理填 `IP:端口`，填完当场测试能否连通）和数据目录 → 必要时启动 Docker Desktop → 有多套时让你选一套或全部 → 补齐主机名和卷名 → 只有本机还没有镜像时才构建（平时不检查更新）→ 检测 DMI → `docker compose up -d` → 打开浏览器 → 第一次成功后在桌面放「goldcage」图标（双击直接用浏览器的独立窗口打开桌面网页） |
| `new-instance`（仅 Mac） | 新建一套：生成 `instances/<名字>/` 下的 env 和 sing-box 配置（新端口、随机主机名、独立数据卷、可选不同的代理）→ 启动 |
| `stop` | `docker compose stop`，数据保留；有多套时可以选一套或全部 |
| `update` | 在容器里运行 `box-update`，升级 Claude 桌面版、Claude Code 和 Chrome |
| `check` | 在容器里运行 `box-check` |
| `config` | 重新设置数据目录并重启 |
| `rebuild` | 更新镜像。Mac：给当前镜像打回滚标签 → 构建 → 停止桌面 → 把数据卷备份到 `~/goldcage-backups/` → 重建 → 自检，失败自动回滚，`--check` 只检查。Windows：拉取最新的底座镜像并重新构建 → 用新镜像重启 |

Mac 脚本都可以在终端里带实例名运行，例如 `mac/start.command work`；`rebuild` 还接受 `--check`。

**数据持久化**：除 `/config` 数据卷和挂载的宿主机目录外，容器里的改动在重建后都会丢失。数据卷设为 `external: true`，`docker compose down -v` 也删不掉它。

## 12. 一机多开

同一份 `compose.yaml` 可以起多套，每套是一个独立的 compose 项目：

| | 默认实例 | 其他实例（例如 `work`） |
|---|---|---|
| 配置 | 根目录 `.env`、`proxy/sing-box.json` | `instances/work/.env`、`instances/work/sing-box.json` |
| compose 项目名 | `goldcage` | `goldcage-work` |
| 端口 | `DESKTOP_PORT`，默认 3000 | 从 3100 起自动分配 |
| 数据卷 | `DATA_VOLUME`（旧安装为 `claudebox-home`） | `desktop-work_config` |
| 主机名、硬件身份、machine-id | 各自随机生成 | 各自随机生成 |

- 相同地区的镜像是共用的，只构建一次。
- `instances/` 已被 `.gitignore` 排除。
- 每套的 sing-box 配置可以指向宿主机上不同的 SOCKS5 端口。
- DMI 覆盖层（`compose.override.yaml`）对所有实例一起生效。
- 命令行操作某一套时，带上项目名和 env 文件：`docker compose -p goldcage-work --env-file instances/work/.env up -d`。
