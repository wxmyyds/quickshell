# Clavis Shell 开发约定

## Project responsibilities

Clavis 是 CMake/Ninja + QML/Quickshell 项目。`shell.qml` 是入口，`AppShell.qml`
负责顶层装配；`Modules/` 放业务模块，`Services/` 放长期状态和系统交互，`Widgets/`
只放展示控件，`Common/` 放主题、尺寸、路径和纯工具，`core/` 放原生 backend 与 QML
plugin。

Clavis 必须能从单独的 clone 构建和测试，不依赖相邻源码树或其构建产物。
发行默认只提供一个 `clavis-shell` 软件包，包含全部第一方功能、辅助进程和可选授权工具。
授权须显式选择，不因合包自动启用。仅在代码规模或实际安装体积明显过大时考虑拆包，
不按功能、进程或权限逐项拆包。
参考仓库只读。服务与界面不得重复实现采样器或协议解析。现有后端、会话和设备权限
边界见 [运行时边界](docs/architecture/runtime-compatibility.md)。

不得恢复 `cast`、已停止维护的系统监测 TUI、天气 CLI 中转、Python 歌词脚本、
release manager、rollback、`current` 软链接、`releases/`、`setup.sh`、`justfile` 或 Makefile。

## 重构与清理原则

- **单一链路**：每项业务只保留一个权威数据源和一条执行路径。预览与正式展示共享计算，
  UI 不重复实现服务、原生 backend 或外部协议的业务逻辑。
- **禁止兜底**：不得用旧实现、伪造值、静默吞错或无限重试掩盖失败。区分首次缺失、
  读取失败和无效数据；保留原文件并报告原因。协议定义的默认值和合法配置迁移不属于兜底。
- **彻底清理**：替换后核查静态引用、动态加载、持久配置、生成输入、翻译、安装与发布清单，
  一并移除失效入口、实现、依赖和文档；不清扫用户数据、生成输出或其他仓库。
- **允许重构**：可以从上层调用链调整模块边界、拆分或合并实现，保留有效配置、对外契约、
  错误与认证信息。重大兼容性变化、破坏性操作和越权事项仍须先确认。

## Development entry

顶层 CMake/Ninja 统一构建原生 module、测试与 QML 安装；构建命令与开发入口见
[docs/development.md](docs/development.md)，仅在准备开发环境或启动 shell 时阅读。
开发入口 `~/.config/quickshell/clavis` 指向源码；Shell 由 `qs -c clavis -n` 直接启动。
新增快捷键使用 `qs -c clavis ipc call TARGET METHOD [ARGUMENTS...]`，保留已有 IPC 绑定。
后端联调与可选设备授权见开发文档。
不得将仓库或构建绝对路径写入 Niri 配置。

## QML modules

- `import Clavis.M3Shapes` 使用 `third-party/m3shapes/` 固定源码，由顶层 CMake
  构建并安装到 `Clavis/M3Shapes`；不依赖外部 `qt6-m3shapes-git`，不覆盖系统 `M3Shapes`。
  更新时同步维护固定提交、源码清单与 Apache-2.0 许可。

- `import qs.Common`、`import qs.Services`、`import qs.Modules.Foo` 是 Quickshell
  root-relative shell modules。纯 QML 目录不得新增手写 `qmldir`。
- `import Clavis.Weather`、`import Clavis.WeatherMap`、`import Clavis.Cava`、
  `import Clavis.Lyrics` 等 native imports 由 CMake 的 `qt_add_qml_module()` 管理，
  不添加无意义的版本号。
- Native QML module 的 build-tree 输出统一在 `build/qml/`；`qmldir`、`*.qmltypes`、
  plugin 是 CMake/Qt 生成物，不能手写或编辑。
- 展示组件不得创建 `Process` 或执行系统命令。服务调用外部程序使用参数数组，
  校验机器响应的 `schemaVersion`、命令、状态和错误。录制会话、进程及临时文件由
  录制后端管理，不绑定到 QML 引擎的生命周期。设备授权与 UI 隔离。
- `Clavis.Lyrics` 只读取当前播放器提供的歌词：Cirrus 使用上游 Unix socket v1，
  其他播放器可提供 MPRIS `xesam:asText`。禁止恢复歌词文件、持久缓存、联网搜索、
  Python 中转或旧 `org.cirrus.Lyrics1` 接口；发现清单不属于歌词文件。歌词区域仅显示，
  不处理拖动、滚轮、点击或 seek。

## Internationalization

面向用户的可翻译源文案统一使用英文，沿用 `qsTr()` / `qsTranslate()` 的 context 与
消歧机制；新增或修改文案时同步维护 `i18n/clavis_en_US.ts`、`clavis_zh_CN.ts` 和
`clavis_zh_TW.ts`。动态值使用占位符，数量使用 Qt numerus，避免拼接翻译片段。

语言选择由 `I18nManager` 统一解析：已保存的用户选择优先，否则匹配系统 UI language
偏好，无匹配时回退英文。切换界面语言不得更改全局地区 locale、单位或天气位置。
语言选项保留自称；中文注释、文档、协议值与用户数据不属于源文案迁移范围。
维护流程与术语见 `docs/internationalization.md`；不得以汉字扫描代替国际化审查。

## Task-specific guidance

仅在相关任务中阅读，不要求每轮读取所有文档：

- 修改 UI 文案、设置页布局或交互：[UI 规范](docs/ui-guidelines.md) 与
  [MD3E 设计规范](docs/md3e-guidelines.md)。复用既有组件，
  保留错误与认证信息；信息密度审查只覆盖本次改动。
- 修改可翻译源文案、翻译目录或语言解析：[国际化规范](docs/internationalization.md)。
- 修改检查工具链或遇到检查失败：[开发检查](docs/development-checks.md)的相关章节。
- 应用 skill 时仅采用适用于当前平台与任务的章节；QML 任务不触发 Android/Web 的
  构建或模拟器检查。设计合规报告仅在用户要求设计审计时生成。

## Test Policy

采用行为 TDD。每个需求先列验收标准和边界清单：谁通过哪个公共入口做什么、可观察结果
是什么、哪些副作用必须不发生。覆盖正常、异常、临界值、权限和幂等；不适用项注明原因。
使用 [任务提示词与示例](docs/development-checks.md#行为测试任务模板)。

1. **红**：新行为或修复一次选一个验收例，先写测试或用已有测试复现，在 Actions 确认
   它因目标行为不满足而失败。编译错误、夹具损坏、环境权限问题或跳过都不算红灯。
   没有证据时明确标注待验证，不跳过红灯直接实现，也不因此自行推送。
2. **绿**：只写满足该例的最小实现。预期来自验收标准，不为通过而改预期、放宽断言或
   跳过测试。需求确实改变时先说明依据并更新规格。修复保留能复现缺陷的回归规格。
3. **重构**：保持行为不变，整理实现和测试，复跑受影响层。纯重构以已有绿色规格为护栏；
   补录既有行为时用反例验证断言，不能把事后补测说成测试先行。允许隔离、可丢弃的
   探索性 spike；探索代码不直接合并，选定方案后从行为测试开始。

- 采用测试金字塔：核心规则优先用快速、确定性的公共接口测试；跨模块、协议与持久化
  用少量契约/集成测试；只为低层无法证明的关键用户旅程保留端到端验收。
  不按语言或 UI 类型排除可观察行为，不用全量端到端替代分层测试。
- 断言公开返回、信号、错误、可见交互和外部副作用。拒绝只有“不崩溃”“非空”或只测
  成功的弱规格。禁止私有访问、内部调用链 mock、内部调用次数或顺序断言、源码匹配、
  对象树或实现布局断言。外部依赖使用遵守真实协议的隔离 fake，验证结果而非调用过程。
- 快慢分层执行。关键路径用变异测试或人工反例审查抽查，指出哪条断言能抓住错误。
  覆盖率仅作参考，不设百分比门槛，不引入覆盖率工具链。格式、lint、语法、构建、
  编译警告、数据解析及差异检查均为质量检查，不能代替测试或红绿证据。

## Workflow and validation

本 fork 的编译、自动化测试、打包和发布统一通过 GitHub Actions 执行，
禁止在开发机执行下文会触发构建或测试的检查入口。本机仅做差异、语法、格式及数据解析检查。
原有检查脚本由 Actions 调用；验证通过后仍须用户明确授权才能合并 PR。

排查 Bug 时，优先从上层调用方、业务流程向下追踪，逐层定位根因。禁止仅因某处暴露异常就直接修改该处，未经分析不得局部打补丁掩盖上层问题。

同步或合并上游提交前，先读取本项目（`AGENTS.md`、`docs/fork-changes.md` 及受影响代码）
与上游对应改动，理解双方差异与 fork 已有修改后再处理，不得直接套用上游补丁。

用户仅请求分析、比较或讨论时，进行回答所需的只读调查，不修改文件或运行无关检查。
用户要求实施时，完成已授权工作和必要验证；可由现有代码与约定确定的细节自行处理。
只有影响结果的重大产品选择、破坏性操作或超出授权范围的事项才询问。

本机修改 QML 后用 `scripts/dev/format-qml.sh` 格式化改动文件，另做 `git diff --check`
及受影响文件的语法、数据解析检查，不运行 `check.sh` 或准备原生构建的 lint 入口。
下表与后文的 `check.sh`、测试及构建范围仅适用于 GitHub Actions，不重复串行执行。
默认范围为 HEAD 以来 staged、unstaged、未跟踪且未忽略的文件，不重排无关文件。

| 改动 | 必要验证（选择对应范围，不是串行清单） |
| --- | --- |
| 文档、静态素材 | `check.sh`，通常仅 diff 空白检查 |
| QML UI，包括共享组件内部的局部视觉或文案调整 | `check.sh`：改动 QML 格式与 lint；行为变化另按验收例执行对应测试，按需视觉检查 |
| 翻译目录或可翻译源文案 | `check.sh`，另按国际化规范更新、编译受影响目录 |
| Shell / Python | `check.sh`：改动文件语法、ShellCheck 及匹配的现有集成测试 |
| `core/`、CMake、`tests/qml/` | `check.sh` 自动 configure/build 并运行现有 CTest |
| QML/JS 纯状态或数学逻辑 | `check.sh` 加对应行为 QtTest；需原生构建时用 `--native` 替代入口 |
| 公共接口、模块解析或依赖影响 | 按下述条件界定范围 |

共享组件被多处引用本身不触发全量检查。改变公共属性、信号、required property、模块
导出或 import 解析时，先界定受影响消费者：能可靠界定则运行对应范围的检查与现有测试；
无法界定、广泛依赖升级或用户明确要求全面检查时使用 `check.sh --full`。
不得以缩小范围为由遗漏消费者；默认脚本按路径选择，不能代替这项判断。

`--native` 在改动检查外强制构建与整组现有 CTest；`--full` 扩展为全树 first-party
质量检查、构建与 CTest，但 QML 格式仍只检查改动文件。普通 UI 不触发整组 CTest。
工具参数、VFS 准备与故障处理见开发检查文档，不手写 `.qmlls.ini`、qmldir 或伪造 lint。

必要验证通过且授权工作完成后停止。只有新修改、具体失败或尚未验证的依赖影响才补跑
受影响阶段；不在末尾再跑全量流程。同一工具/环境阻断只诊断一次；确认是工具问题后，
保留阻断结果并继续可独立执行的必要检查，不伪报全部通过，不顺手迁移工具链。

默认不安装、不重启进程、不提交；这些操作需用户明确要求。检查不得 sudo、修改系统或
启动持久后台服务。不得手改 build、用户 Niri 配置、系统 Qt import 根或已安装文件来
修复源码；正常 CMake 生成构建产物除外。

最终回复说明完成内容、必要验证结果及未验证或阻断事项。QML advisory warning 报告
数量与日志位置，不称零警告通过；没有相关 tests 时如实说明。正常成功不逐条复述命令，
仅需要用户操作时提供步骤。除非用户要求，不新增开发总结或审计报告。
