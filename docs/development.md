# 开发流程

M3Shapes 源码固定在 `third-party/m3shapes/`，随 Clavis 的 CMake 构建生成
`build/qml/Clavis/M3Shapes`，QML 使用 `import Clavis.M3Shapes`。不需要安装
外部 M3Shapes 包，也不要向构建目录复制系统模块或创建同名软链接。

本 fork 的编译、自动化测试和打包只在 GitHub Actions 执行。以下命令说明开发入口与
构建树的关系，不是本机验证步骤。切换软链、安装或重启均须单独授权。

源码开发使用 Quickshell 的 XDG 配置优先级和 CMake 生成的 import tree：

```bash
mkdir -p ~/.config/quickshell
ln -sfn ~/Projects/clavis ~/.config/quickshell/clavis

cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug
cmake --build build

MALLOC_CONF="${MALLOC_CONF-thp:never,narenas:4,dirty_decay_ms:3000}" \
CLAVIS_NIRI_CONFIG="$PWD/build/bin/clavis-niri-config" \
QML_IMPORT_PATH="$PWD/build/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}" qs -c clavis -n
```

源码目录优先于 `/etc/xdg/quickshell/clavis`。QML 保存后可热重载；C++ plugin 需要
重新构建并重新加载 Shell。Shell/CLI 日志由各自工具负责，不在文档或脚本中使用
`nohup`、`disown` 或丢弃到 `/dev/null`。

### 开发配置软链

上面主流程中的 `~/.config/quickshell/clavis` 软链只在开发期间存在：开始开发时
创建，结束开发时删除，让 Shell 回退到 `/etc/xdg/quickshell/clavis` 的安装副本。

```bash
# 结束开发，恢复安装副本
rm -f ~/.config/quickshell/clavis

# 下次开始开发（与主流程同一条命令）
ln -sfn ~/Projects/clavis ~/.config/quickshell/clavis
```

删除后需重启 Shell 才会切到安装副本；重启前先确认会话未锁定。

注意：`assets/icons/weather/meteocons/` 由 release 流程在源码准备阶段解压，且被
`.gitignore` 忽略，源码树里只有 `.gitkeep`。通过开发软链运行源码时，该软链使
`Quickshell.shellDir` 指向源码树，而任一侧边栏/仪表盘天气图标从
`assets/icons/weather/meteocons/` 读取，因此源码树缺资源时天气图标不显示（日志
表现为 `MeteoIcon.qml ... Cannot open: .../meteocons/svg/...`）。需要源码开发时
展示天气图标，先在源码树补资源：

```bash
scripts/ci/release.sh bundle-resources --directory . --cache .packaging/resource-cache
```

该命令按 `packaging/dependencies.json` 的固定 URL 与 SHA-256 下载并解压。删除软链
后不必保留这些被忽略的资源，但重新开发前需要重新生成。

`clavis-shell.service` 在启动前设置 jemalloc 的内存策略：禁用分配器的透明大页、
限制自动 arena 数量为 4，并将空闲脏页回收时间设为 3 秒。直接运行
`qs -c clavis -n` 时也应像上面一样传入 `MALLOC_CONF`；此写法保留已显式设置的值
（包括空值）。不使用 jemalloc 的 Quickshell 构建会忽略它，不需要预加载分配器。
该变量不能放进 `shell.qml` 的 Env pragma，解析 QML 时分配器已经初始化；更改策略
需要重新启动进程，热重载不生效。服务的自定义策略可通过用户 drop-in 的
`Environment="MALLOC_CONF=..."` 覆盖。

正式安装由发行版打包流程负责；本仓库默认只构建和测试源码，不创建运行时版本快照。

键盘锁状态由 `core/keyboardleds` 提供：`clavis-keyboard status --format json` 用于诊断，
`clavis-keyboard watch --format jsonl` 由 `KeyboardLockService` 的单个 Process 管理。
启动、设备恢复和重同步快照不弹 OSD，真实切换才触发提示；无定期查询或静默超时。
权限不足时保持不可用，如有需要由用户单独选择 `clavis-access keyboard enable`；它授权整个键盘设备，并非仅指示灯。
`Clavis.Keyboard` 仅保留依赖 Qt 输入事件的快捷键录制。libudev 仍由背光 backend 使用。
剪贴板 watcher 继续由独立的 systemd 用户服务管理，不随键盘进程退出而停止。

亮度服务直接使用 `Niri.currentOutput`，不再启动 focused-output 查询进程。内置背光由
`BacklightState` 订阅 backlight udev 事件并读取 `actual_brightness` / `max_brightness`，
设备按名称排序选择，`brightnessctl` 写入显式使用同一设备。启动、设备事件及自身写入结束
时读回，无周期轮询；驱动若不为外部硬件亮度变化发送事件，该变化不会自动同步，需人工
在对应硬件上验证。DDC 检测、读取及写入节流保持原有流程。

键盘状态服务区分 `connecting`（尚未收到可信快照）、`ready`（状态可信）、
`reconnecting`（进程退出后有限重连）和 `unavailable`（明确不可用或重连耗尽）。
`available` 仅在 `ready` 时为 true；未知的 `capsLock` / `numLock` 为 null。
`supported` 在可信快照后为 true，仅跨进程重连保留；明确不可用响应、协议错误或
重连耗尽将其清除。不通过授权配置推断可信状态，也不将其持久化。
设置中心 Keyboard indicators 分区、两个锁屏的键盘状态 UI 和键盘 OSD 都使用
`available` 控制呈现；暂时重连也隐藏。隐藏不会重置 OSD 偏好，恢复快照仅更新基线。

## 原生工具与服务

所有后端和 QML 插件共用顶层构建，开发入口应把同一次构建的 `build/bin` 放到 PATH 最前，
使用对应的 `build/qml`。`clavis-ctl doctor --json` 区分命令缺失、服务状态和设备可用性。
基础 unit 直接运行 `qs` 或 `clavis-clipboard`，不依赖 Python 虚拟环境。旧用户 drop-in
优先于基础 unit，切换前请检查实际生效的 ExecStart，切勿直接删除用户配置。
