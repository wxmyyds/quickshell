# CMake 安装布局

Clavis Shell 使用标准 CMake 安装，不维护应用内版本管理器：

```text
/etc/xdg/quickshell/clavis/       QML 源码、assets、scripts、themes
/usr/lib/qt6/qml/Clavis/          Clavis 原生 QML modules（含 M3Shapes）
/usr/lib/systemd/user/            clavis-shell.service、clavis-clipboard.service
/usr/bin/clavis-ctl               原生命令入口（key 为兼容链接）
/usr/bin/clavis-access            Arch 包内的可选设备授权管理工具
/usr/share/clavis/                未启用的键盘授权规则模板
/usr/bin/clavis-sysmon            系统身份与指标
/usr/bin/clavis-keyboard          键盘锁指示灯
/usr/bin/clavis-clipboard         剪贴板历史和监听
/usr/bin/clavis-recording         录屏和录音会话
/usr/lib/clavis/clavis-cpu-power  仅供采样器使用的 RAPL 读取工具
/usr/bin/clavis-mcu               原生配色工具
/usr/bin/clavis-niri-config       Niri 配置编辑、显示器预览与恢复
```

内置 M3Shapes 由 `third-party/m3shapes/` 固定源码构建为 `Clavis.M3Shapes`，
库、plugin、qmldir 和 qmltypes 随 Clavis 安装至 `Clavis/M3Shapes/` 并纳入
DESTDIR staging；它不覆盖外部包的 `M3Shapes/` 目录。

路径通过 `CMAKE_INSTALL_PREFIX`、`CMAKE_INSTALL_BINDIR`、`CMAKE_INSTALL_LIBDIR`、
`CLAVIS_QML_BUILD_DIR`、`CLAVIS_QML_INSTALL_DIR`、
`CLAVIS_CONFIG_INSTALL_DIR` 和 `CLAVIS_SYSTEMD_USER_INSTALL_DIR` 覆盖；安装支持
`DESTDIR`，CMake 不调用 sudo、启用服务或授予权限。

用户 XDG 配置目录由 Quickshell 自己选择：`~/.config/quickshell/clavis` 存在时优先，
否则回退到 `/etc/xdg/quickshell/clavis`。开发 import tree 位于 `build/qml`，不复制
到系统 Qt import 根。

Themes 内置 registry 与模板继续由 `core/CMakeLists.txt` 安装至
`${CLAVIS_CONFIG_INSTALL_DIR}/themes/`。QML 通过 `Paths.builtinThemeDir`
（`Quickshell.shellDir + "/themes"`），脚本通过自身 `scripts/lib/` 相对于 shell root
的位置定位资源，因此 source-tree 与系统安装使用相同相对布局，不依赖旧 `defaults/`
路径。用户 registry 是独立的 `$CLAVIS_CONFIG_HOME/themes/`；安装不会创建或写入
任何用户 HOME，也不会复制内置模板作为用户 defaults。新增脚本与 jq 解析文件由现有
scripts 目录安装规则自动包含，无需新的原生 plugin 或 Python 运行时。

Arch 打包显式使用 `/usr` prefix 和 `/etc/xdg/quickshell/clavis` 配置目的地。
天气 SVG/Lottie 来自固定校验值的完整 release source；不依赖开发机的 ignored assets。
发布、CI、开发检查和安装器工具不安装到 shell 的运行 scripts 目录。
