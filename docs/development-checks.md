# 开发验证

完整验证由 GitHub Actions 执行。开发机只做差异、格式、语法和数据解析检查，
不运行会准备原生构建、执行测试或启动 Shell 的入口。以下说明 CI 中的 `scripts/dev/check.sh`。它检查 HEAD 以来的 staged、unstaged 和未忽略的
未跟踪文件；文档改动不会调用 Qt、CMake 或 CTest。已提交改动不在默认范围内，需要在
提交前验证；审查整个 checkout 用 `--full`。

| 范围 | 执行内容 |
| --- | --- |
| 所有改动 | `git diff --check HEAD` |
| 改动 QML | Qt 6 qmlformat 比较、qmllint（必要时准备 native build 与真实 Quickshell VFS） |
| 改动 first-party C++ | clang-format 检查 |
| 改动 Shell | bash 语法与 ShellCheck；Niri 包装脚本通过原生构建执行配置契约，主题模板按路径选已有集成测试 |
| 改动 Python | 内存编译检查，不写 `__pycache__` |
| core、CMake、QML tests | configure/build、全部现有 CTest |

QML 格式写入用 `scripts/dev/format-qml.sh`，然后只运行 check；不要再单独重复
format-check 和 lint。`--native` 强制构建/CTest；`--full` 扩展为全仓质量检查与
构建/CTest，但不要求 legacy QML 全树格式迁移。显式格式审计用
`format-qml.sh --check-all`，写入全树用 `--all`。

验证范围和扩大检查的条件统一见 [AGENTS.md](../AGENTS.md#workflow-and-validation)。
共享组件内部的视觉调整不自动触发全量检查。已有构建可用
`ctest --test-dir build -R '<test-name>' --output-on-failure --no-tests=error`
运行受影响测试；需要原生构建时先 build。QML 单元测试注册为 `qml_unit_tests`。

Spotlight 的设置声明、快捷操作目录或生成器变更时，入口也会生成并校验搜索目录；
无原生构建需求时单独运行目录协议测试，有构建需求时由 CTest 统一运行。

## 行为测试任务模板

遵循 [行为 TDD 约定](../AGENTS.md#test-policy)。以下提示词可直接用于开发任务、缺陷复现和评审。
按需求填写即可，不另建审计报告。

> 先写验收例，不读实现反推答案。给定【角色、权限、初始状态】，当【通过公共入口提交输入】，
> 则【精确的输出、错误或可见状态】，并且【持久化结果或禁止的副作用】。
> 列出正常、异常、边界两侧及等号、拒绝授权、重复请求的用例和期望；不适用项说明原因。
> 为每例选择能证明它的最低层级，说明外部 fake 遵循的输入、输出与失败协议，标记快慢。
> 先给出测试差异；记录 Actions 中期望与实际的差异，排除夹具和环境失败后再实现。
> 最小实现通过后再重构，复跑受影响层。附红、绿、重构后结果和关键反例；未运行写明原因。

例如，安装器接收最低版本要求时，验收的是包管理器可见的结果，而非是否调用某个比较函数：
满足最低版本可以安装，低于要求明确拒绝且不构建；损坏的下载不能安装；未授权时不得安装
权限子包；重复解析已满足的要求不得重复安装。人工抽查：若将“低于”改为“低于或等于”，
等于下限的成功例应能发现这个错误。不能仅断言抛出任意异常。

### 执行分层（仅 Actions）

测试层级由验证目标决定，运行速度由成本决定。核心公共接口通常为快测；需要启动进程、
总线、合成器协议或等待恢复期限的套件通常为慢测。新 CTest 在注册处标记 `fast` 或 `slow`。
已有构建可用 `-R` 定位单个规格。完整检查和包检查先运行 `-L '^fast$'`，成功后再运行
`-LE '^fast$'`，后者也包含漏标的测试。两个阶段都保留失败输出与空集合报错；单跑快测
不能替代受影响的慢测。已有行为的测试迁移只报告实际验证，不补造历史红灯。

## QML 工具与生成物

Qt 6 工具优先使用 `/usr/lib/qt6/bin/`，可用 `QMLFORMAT` / `QMLLINT` 覆盖；
不得误用 PATH 中的 Qt 5。`.qmlformat.ini` 采用 4 空格、Unix newline，关闭 import/order
normalize。仅明确格式迁移时使用全树写入 `--all`；`--check-all` 不属于日常 gate。

`.qmlls.ini` 是 Quickshell 生成且被忽略的机器文件，不得提交。先准备 native build，
由 `lint-qml.sh` 生成或刷新真实 tooling VFS，再读取 `buildDir` / `importPaths` 并作为
`-I` 参数传给 qmllint。普通 QML 任务由脚本按需准备，不额外重复构建。

## 依赖（Arch Linux）

由人工根据缺失项安装。下列命令仅作为参考，检查脚本不会运行 pacman 或 sudo。

```bash
sudo pacman -S --needed base-devel cmake ninja qt6-base qt6-declarative \
  qt6-shadertools qt6-tools qt6-wayland qtkeychain-qt6 libpipewire glib2 gvfs \
  clang shellcheck python git libxkbcommon systemd-libs wayland wayland-protocols
# libcava 的 AUR 包提供所需共享库与 pkg-config 接口，另行构建安装。
# 主题模板集成测试需要 jq（引擎为本地构建的 clavis-mcu）：
sudo pacman -S --needed jq
# Niri 配置与显示预览集成测试需要 niri validate（不会启动 compositor）：
sudo pacman -S --needed niri
```

Dock 文件区的 `Clavis.Files` 模块使用 Qt Concurrent 和 `gio-unix-2.0`；废纸篓浏览、计数与变更通知需要 GVfs 的 trash backend。图片直接使用 Qt 图像加载，其余文件预览复用有效的 freedesktop 缩略图缓存，未命中时显示系统 MIME 图标。

窗口预览模块需要 `wayland-protocols >= 1.41`；协议代码由构建时的 `wayland-scanner`
生成。标准 niri 会话未提供单窗口捕获协议时，Dock 自动使用标题模式。

M3Shapes 是 `third-party/m3shapes/` 中的固定源码，CMake 随 Clavis 构建
`Clavis.M3Shapes`。`lint-qml.sh` 要求 `build/qml/Clavis/M3Shapes` 已生成，
从 build import 根解析；CI 不再安装外部 M3Shapes 包。

`base-devel` 提供编译器和 pkgconf 等构建工具；`clang` 提供 clang-format。
Qt 6 的 qmlformat、qmllint、qmltestrunner 属于
[qt6-declarative](https://archlinux.org/packages/extra/x86_64/qt6-declarative/files/)，
LinguistTools 属于 [qt6-tools](https://archlinux.org/packages/extra/x86_64/qt6-tools/)。
Quickshell 的 `qs` 也必须可用；沿用本机已有的发行版或 `quickshell-git` 安装，
不要为了检查替换正在使用的 Quickshell。Cava 必须提供 `libcava` 或 `cava` pkg-config
开发接口；只存在可执行程序还不够。

可用 `pacman -Q` 查询上述包；检查具体工具时：

```bash
/usr/lib/qt6/bin/qmlformat --version
/usr/lib/qt6/bin/qmllint --version
pkg-config --modversion libpipewire-0.3
pkg-config --modversion libcava # 或 cava
```

## 失败处理

`check.sh` 将输出写入临时 `clavis-check.*` 目录，失败只显示末尾 60 行和日志路径。
正常成功清理日志；QML warning 保留日志。优先读失败阶段，不反复运行整个入口。
CTest 摘要保留测试跳过信息；跳过不等于通过。单独选择主题模板集成测试时缺少
jq 或未构建 clavis-mcu 时会标记跳过；不能计作通过。

QML tooling 依赖 Quickshell 生成的 `.qmlls.ini` 及其 VFS；不能伪造 qmldir 或 import
路径来“修好 lint”。如果 offscreen 启动未产生有效 VFS，脚本会报告日志与图形会话
恢复命令。人工在有图形会话的终端按脚本提示运行（需要 build/qml 在 import path
中），再重试失败阶段。Qt/Quickshell 升级后可能需要重新 build 并刷新 tooling。
这类问题不是再安装一个格式化包就能解决的。

同一个环境阻断只诊断一次，报告未完成项和恢复方式。通过的阶段不为最终总结重复运行。

### 格式化工具阻断

普通格式差异应修正后继续；只有已确认的版本不兼容、格式化不收敛等工具问题才属于
阻断。`check.sh` 当前遇到失败即退出，不会自动继续其他阶段，也没有跳过格式的选项。
此时保留失败日志，按本次范围单独运行不依赖格式化的 `scripts/dev/lint-qml.sh`，以及
确有需要的语法、构建或现有测试。不要重跑已通过阶段，也不要修改脚本来隐藏失败。
最终分别说明已通过、阻断和未执行项；提供对应日志中的人工恢复命令。

本地 native module 增加导出后，qmllint 使用 `--bare` 和显式 import 根，避免 Qt
默认的已安装模块优先于 build/qml，造成新增类型无法识别。仍使用真实 Quickshell VFS，
不编辑系统 import 根或生成的 qmldir。
