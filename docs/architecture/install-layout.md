# 安装布局

## Arch 软件包

以下是 `clavis-shell` 包的安装结果，不是所有 CMake 安装的默认值。设备授权工具和未启用的规则
模板由 [Arch 打包模板](../../packaging/arch/PKGBUILD.in) 提供。安装文件不等于授予权限。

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

## 系统资源和用户配置

Quickshell 优先选择用户 XDG 配置中的 `quickshell/clavis`，其次为系统安装副本。
[开发软链](../development.md#开发配置软链)不替换已安装文件。开发 QML 模块不复制到系统导入目录。
Clavis 自带的 `Clavis.M3Shapes` 与系统的 `M3Shapes` 可以共存。

内置主题和模板只读，安装不写用户主目录，也不复制模板到用户目录。注册方式见
[主题模板](config-isolation.md#主题模板注册与启用状态)。运行资源不依赖本地构建缓存；
`scripts/dev`、`scripts/ci` 和 `scripts/install` 不随 Shell 运行脚本部署。

## CMake 安装边界

安装支持 `DESTDIR` 暂存。相对目标使用 `CMAKE_INSTALL_PREFIX`，绝对目标不随此前缀重新定位。
命令、库和 QML 模块目录可通过 `CMAKE_INSTALL_BINDIR`、`CMAKE_INSTALL_LIBDIR` 和
`CLAVIS_QML_INSTALL_DIR` 指定。Shell 配置和用户服务分别使用 `CLAVIS_CONFIG_INSTALL_DIR`
与 `CLAVIS_SYSTEMD_USER_INSTALL_DIR`。CMake 不调用 sudo、不启用服务、不授予设备权限。
