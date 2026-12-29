# 配置与启动所有权

Clavis 配置目录默认为 `$XDG_CONFIG_HOME/clavis`，可用 `CLAVIS_CONFIG_HOME` 指定绝对路径。
`config.json` 保存个性化设置，可用 `CLAVIS_PERSONALIZATION_CONFIG` 单独指定这个文件。界面偏好与
Dock 设置分别保存在 `ui-preferences.json` 和 `dock.json`。剪贴板历史上限使用 `$XDG_CONFIG_HOME/key/clipboard.json`。

Niri 主配置、布局和用户片段由用户管理。安装、启动、打开页面和文件监听都不等于授权写入 Niri 配置。
Shell 和剪贴板监听服务可独立启用，跟随 Niri 用户会话；不接管输入法、托盘程序或认证代理的启动。
参见[安装与授权](../installation.md)。

## Niri 托管片段

片段路径相对于实际主配置。只有显式接入对应功能才创建缺失的片段，并在主配置末尾追加缺失的
顶层 include。保留已有文件（即使为空）；显式接入热角时会修复片段中的原生热角禁用项。
识别普通、可选、间接及等价路径的 include。删除文件或 include 后停止生成并重新提示。

| 片段 | 职责 | 显式入口 |
| --- | --- | --- |
| `clavis/effects.kdl` | Clavis 表面的 X-Ray 规则，不接管全局模糊 | 显示 → 效果 |
| `clavis/cursor.kdl` | 光标主题、尺寸和隐藏选项 | 显示 → 个性化 → 主题 |
| `clavis/layer-rules.kdl` | 概览图层规则和全局透明工作区背景 | 显示 → 个性化 → 壁纸 |
| `clavis/binds.kdl` | 用户在快捷键页新增的绑定及完整覆盖 | 系统 → 常规 → 快捷键 |
| `clavis/outputs.kdl` | 用户确认后保存的显示器设置，不覆盖其他文件中的同名输出 | 显示器设置 |
| `clavis/minimize-animation.kdl` | 最小化动画样式，保留其他动画选项 | 系统 → 界面 → Dock |
| `clavis/hot-corners.kdl` | 禁用 Niri 原生热角，保留其他手势 | 热角设置 |

参见[背景效果](../shell-background-effects.md)和[壁纸与概览](../wallpaper-backends.md)。

- 尊重 `NIRI_CONFIG` 和可确认的自定义启动路径，否则使用 XDG 路径。目标有歧义、主配置缺失、
  文件不可写、为链接或特殊文件时拒绝写入，不提权、不另建主配置。解析配置不执行其中的动作。
- 提交前校验候选配置并检查外部改动。主配置修改前保留独立备份。快捷键允许保存可解析但被
  `niri validate` 拒绝的配置，须显示原因；校验程序无法启动、崩溃或超时仍中止写入。
- 多文件更新不保证整体原子性。失败时只撤销仍与本次写入一致的内容，保留外部编辑，报告未恢复项。
  普通编辑不主动重启或重载 Niri。编辑期间保留草稿，遇到外部版本变化时要求取消并重载。

### 显示器预览

预览只临时改变输出，确认后才保存、请求重载并核对实际结果。取消、超时、Shell 退出或连接变化时，
尝试恢复仍连接且身份匹配的输出。保存后验证失败同样遵守外部改动保护规则。

### 快捷键

- 首次接入时的行为见[默认键位与冲突](../ipc.md#默认键位)。按完整的动作表达式（含参数类型）归组；
  目录占位不写入配置，参数模板必须由用户填写。每个绑定的标题和选项独立，区分缺失、空串与 null。
- 修改外部绑定的标题或选项时建立同键的完整覆盖，不修改源文件。不可直接删除外部绑定或改键，
  可另加新键。托管项可以更新、改键或删除；移除覆盖后重新显示外部绑定。托管键冲突须显式解决。
- 后续 include 仍可覆盖托管项。保留顺序，显示来源及覆盖状态。区分符号覆盖与实际按键冲突，
  例如 Mod 与实际修饰键的别名。滚轮、switch-events 等非托管内容不变。
- 仅在设置窗口获准抑制快捷键期间录制，失焦或关闭立即释放。无法匹配当前布局时可手填 XKB 键名。

## 主题模板注册与启用状态

内置模板只读，不复制到用户目录。`$CLAVIS_CONFIG_HOME/themes/config.toml`（默认
`$XDG_CONFIG_HOME/clavis/themes/config.toml`）只注册用户模板；没有注册的文件不自动生效。
同层 ID 必须唯一，用户 ID 不覆盖内置 ID；`quickshell` 保留给核心调色板。

支持以下 TOML 子集：

```toml
[templates.ghostty]
input_path = "templates/ghostty.conf"
output_path = "~/.config/ghostty/themes/Clavis"
post_hook = "optional command"
```

字段使用单行双引号字符串，支持 `\"`、`\\`、`\b`、`\f`、`\n`、`\r`、`\t` 和
`\uXXXX` 转义，以及空行和 `#` 注释。`post_hook` 可省略。不支持 inline table、
多行/单引号字符串、其他字段或完整 TOML 等价写法；不支持的内容会报告错误。
ID 区分大小写，由字母、数字、下划线、连字符组成，可用单个点连接这些片段。
含点 ID 必须写为 `[templates."editor.custom"]`，避免被 TOML 当作嵌套 table；管理器
统一输出带引号的 ID，不擅自改名。

输入相对路径以所属 registry 目录为基准；输出必须是绝对文件路径、`~/...` 或
`$HOME/...`。路径不执行变量/命令替换，不使用 `eval`，剩余 `$`、反引号和控制字符
会被拒绝。

`theme.themeTemplates` 按 ID 保存开关，保留未知但合法的 ID。首次发现时内置模板默认开启，用户模板
默认关闭，显式状态优先。无效模板不可启用。添加时校验字段、路径和 ID，复制普通 UTF-8 模板并注册；
模板表达式在生成时才渲染。失败不得发布不完整的注册表，外部编辑和符号链接配置不得被覆盖。

**启用模板即信任其内容。** `post_hook` 是以用户权限执行的任意命令，不受沙箱隔离，没有独立开关
或额外确认。添加和验证不运行命令。启用前应能查看命令，修改已启用的模板时需谨慎。

移除用户模板时只清理其注册、开关和托管目录内未被其他模板引用的直属普通源文件。外部、共享及
符号链接源文件保留。**关闭或移除模板均不得删除 `output_path` 指向的文件。** “打开位置”请求文件管理器
选中模板源文件；无法选中时尝试打开所在目录，不改变默认文件管理器。

### 生成接口

核心浅色与深色配色使用同一种子，分别写入 `$CLAVIS_GENERATED_HOME/clavis/colors-{light,dark}.json`。
生成不修改注册表。`--mode` 优先于 `CLAVIS_THEME_MODE`，只影响外部模板。省略 `--templates` 默认
选择内置模板；`--templates ''` 仅生成核心配色。

生成脚本的标准输出为 schemaVersion 1 的 JSONL，事件为 `core-ready`、`core-error`、`external-error`、
`finished`。退出码 0 表示成功，3 表示核心成功但外部失败，其他非零表示核心或调用失败。外部模板
失败不撤销已完成的核心配色，也不阻止其他模板继续生成。命令阻塞可能延迟后续模板。

## Spotlight 应用排序与使用记录

`ui-preferences.json` 的 `spotlightAppOrder` 支持 `smart`、`most-used`、`recently-used`、`name`，
缺失或非法时按名称排序。智能排序兼顾频率与最近使用时间。列表和网格共用排序；搜索相关度优先，
同等相关度才按用户偏好比较，最后按名称和 desktop ID 确定稳定顺序。

Spotlight 和 Dock 共享应用使用记录。启动请求被接受后，按 desktop ID 更新 `launchCount` 和 Unix 毫秒
`lastLaunchedAt`，不推断应用窗口已经出现。记录文件 `spotlight-app-usage.json` 位于 `CLAVIS_STATE_HOME`
指定的目录，默认为 `$XDG_STATE_HOME/clavis`。文件缺失时从空记录开始；不可读、格式损坏或版本未知时
保留原件，仅在本次会话内继续计数。
