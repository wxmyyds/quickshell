# 开发流程

源码开发使用 Quickshell 的 XDG 配置优先级，不覆盖系统安装。编译、自动化测试和打包只在
GitHub Actions 进行，见[开发验证](development-checks.md)。切换开发软链、安装和重启均需单独授权。

## 开发配置软链

在仓库根目录执行，或使用脚本的绝对路径：

```bash
scripts/dev/link.py create   # 指向此仓库
scripts/dev/link.py remove   # 恢复安装副本
```

脚本按自身位置定位源码，管理 `$XDG_CONFIG_HOME/quickshell/clavis`，默认
`~/.config/quickshell/clavis`。两个命令均可重复执行，也识别手工创建、指向当前仓库的链接。
同名文件、目录、断链或指向其他位置的链接会阻止操作，不会被替换或删除。

移除时清理开发软链和脚本自己的目录标记，仅回收脚本创建且仍为空的目录。已有目录、其他配置、
源码和构建产物不受影响。若因父目录权限不足而清理失败，恢复写权限后可再次执行 `remove`。

脚本不会重启 Shell。切换后需要重新启动 Shell 才能使用新的配置来源；
重启前确认会话未锁定。没有用户覆盖时使用[安装副本](architecture/install-layout.md)。

## 运行源码

若已有与源码匹配的构建树，从仓库根目录启动。PATH 只决定普通命令的查找顺序，
不改变[受限功耗工具](architecture/cpu-power-security.md)的安装路径。

```bash
PATH="$PWD/build/bin:$PATH" \
CLAVIS_NIRI_CONFIG="$PWD/build/bin/clavis-niri-config" \
QML_IMPORT_PATH="$PWD/build/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}" \
MALLOC_CONF="${MALLOC_CONF-thp:never,narenas:4,dirty_decay_ms:3000}" \
qs -c clavis -n
```

QML 支持热重载。已加载的原生插件不能通过重新加载 QML 替换。不要把构建产物复制到系统
Qt 导入目录，也不要将开发路径写入 Niri 配置。保留终端诊断信息，不隐藏启动错误。

Git 克隆不含发布包里的 Meteocons 天气资源。如需在源码中显示天气图标，资源准备命令为：

```bash
scripts/ci/release.sh bundle-resources --directory . --cache .packaging/resource-cache
```

该命令使用[依赖清单](../packaging/dependencies.json)固定的资源和校验值。软链操作不下载或清除资源。

修改 Spotlight 着色器时，源码与已提交的 `.qsb` 必须同步。在 Actions 中用
[着色器编译脚本](../scripts/build/compile-launcher-shaders.sh)生成对应资源。

## 服务与权限

`clavis-ctl doctor --json` 用于检查运行环境。排查版本差异时核对用户配置、PATH、QML 导入路径与
用户服务覆盖项，不直接删除用户配置。参见[运行时边界](architecture/runtime-compatibility.md)、
[快捷键与 IPC](ipc.md)和[可选设备授权](installation.md#explicit-choices)。
