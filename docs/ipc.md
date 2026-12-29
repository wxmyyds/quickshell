# 快捷键与 IPC

启动 Shell、查询可用方法和发起调用分别使用：

```bash
qs -c clavis -n
qs -c clavis ipc show
qs -c clavis ipc call TARGET METHOD [ARGUMENTS...]
```

下文的 `spotlight open` 等简写均为 `ipc call` 后的参数。新增 Niri 快捷键显式选择配置名，
逐项传参，不拼接 shell 命令或写入源码路径：

```kdl
spawn "qs" "-c" "clavis" "ipc" "call" "keystone" "hub"
```

已有标准 `key ipc call` 绑定可被识别，保留原文本。旧脚本可按下表迁移：

```text
key shell                 → qs -c clavis -n
key shell --daemon        → qs -c clavis -n -d
key shell --kill          → qs -c clavis kill
key shell --log           → qs -c clavis log
key ipc show              → qs -c clavis ipc show
key ipc call A B ...      → qs -c clavis ipc call A B ...
```

## 默认键位

在设置中心显式接入快捷键时，只有缺少 `clavis/binds.kdl` 才生成下表中的绑定。已有文件即使为空
也不会填充，升级不补回已删除的绑定。默认禁用按键重复，`Mod` 跟随 Niri 主修饰键。

**键位冲突不会阻止创建片段。** Clavis 保留外部绑定并标记冲突。接入成功不代表配置已获 Niri
接受；请在快捷键页检查诊断，修改或删除冲突的托管项。详见[配置所有权](architecture/config-isolation.md#快捷键)。

| 快捷键 | 功能 | IPC 目标、方法和参数 |
| --- | --- | --- |
| Mod+Space | Spotlight 搜索 | spotlight toggle |
| Mod+Slash | 快捷键配置图 | shortcut-map toggle |
| Mod+BackSpace | 电源菜单 | power-menu toggle |
| Mod+Shift+Space | 网页搜索 | spotlight web |
| Mod+Alt+V | 剪贴板历史 | spotlight openMode clipboard |
| Mod+Alt+W | 壁纸选择 | spotlight openMode wallpapers |
| Mod+N | 通知与信息侧栏 | sidebar toggle dashboard |
| Mod+A | 快捷设置侧栏 | sidebar toggle quicksettings |
| Mod+Ctrl+Comma | 设置中心 | control-center toggle general |
| Mod+Shift+W | Keystone 主面板 | keystone hub |
| Mod+Shift+T | 工具面板 | keystone tools |
| Alt+Shift+L | 锁屏 | lock open |

## 侧栏、快捷键图和歌词

- `sidebar` 的 `open`、`close`、`toggle` 接受 `dashboard` 和 `quicksettings`，按内容而非边缘选择侧栏。
  旧参数 `left` 和 `right` 分别对应这两种内容，不随配置位置改变。返回值由大写目标名和 `_OPEN` 或
  `_CLOSED` 组成，例如 `DASHBOARD_OPEN`、`LEFT_CLOSED`。未知目标返回 `INVALID_SIDE`。
- 不同侧可以同时打开；同侧只保留最近请求的侧栏。再次切换待展开项可取消，Esc 可关闭全部。
  `sidebar open weather` 和 `sidebar open drawer` 进入信息侧栏的指定页；`toggle` 只在该页已打开
  时关闭，否则切换到该页。两项均返回信息侧栏状态，不分配默认键位。
- `shortcut-map` 提供无参数的 `open`、`close`、`toggle`，无需先打开设置中心。
- `keystone lyrics` 在当前输出切换歌词，找不到匹配输出时使用首个屏幕。展开会收起其他面板，
  返回 `LYRICS_OPENED` 或 `LYRICS_CLOSED`。Keystone 或目标屏幕不可用时返回 `KEYSTONE_UNAVAILABLE`。
  该动作没有默认键位。

## Spotlight

`spotlight open`、`spotlight search`、`spotlight openMode search` 和 `spotlight toggle` 的打开方向
进入默认搜索。重复打开会聚焦，不会关闭。用 `spotlight openMode MODE` 直接进入 `apps`、
`wallpapers`、`clipboard`、`files` 或 `commands`；也可用 `spotlight files` 和 `spotlight commands`。
`openMode` 不识别模式时返回 `INVALID_MODE`。显式切换模式会清除临时工具和展示偏好，不改写用户配置。

| 操作 | 结果 |
| --- | --- |
| Ctrl+0 | 返回默认搜索，保留普通查询，清除工具参数和命令草稿 |
| Ctrl+1 / 2 / 3 / 4 | 依次进入应用、壁纸、剪贴板和文件 |
| Tab / Shift+Tab、Enter | 展开并循环选择模式，确认进入；不补全输入 |
| Ctrl+K | 进入网页搜索，Esc 返回先前模式 |
| 文件模式中按住 Ctrl | 显示所选项的父路径 |
| 文件模式中 Enter / Ctrl+Enter | 打开文件或进入目录 / 请求文件管理器定位 |

搜索范围、导航与安全限制见 [Spotlight](architecture/spotlight-search.md)；剪贴板的还原与选择见
[剪贴板历史](architecture/clipboard.md)。

### 命令和临时工具

`spotlight command NAME` 使用不带斜杠的命令名，例如 `light`、`find-settings`、`actions`、`map`。
只接受命令面板允许的动作，不接受仅限当前会话的展示选项。成功返回 `OK`，无效命令返回
`INVALID_COMMAND`，Dock 正在处理外部拖放时返回 `BUSY`。Spotlight 关闭时也可切换主题、打开设置或地图。

输入 `>` 立即进入命令面板；输入 `/` 后按 Enter 执行完整命令。未知命令不会激活搜索结果。
用 `\/etc`、`\>hello` 搜索字面量。工具参数不作为新命令解析。

| 输入 | 作用 |
| --- | --- |
| `/default`, `/apps`, `/wallpaper` (`/wallpapers`), `/clipboard`, `/files`, `/commands` | 进入对应基础模式 |
| `/search` (`/web`) | 网页搜索，不是默认搜索 |
| `/find-settings`, `/actions` | 仅搜索设置或 IPC 动作 |
| `/light`, `/dark`, `/settings`, `/map` | 切换主题、打开设置或独立地图 |
| `/list`, `/grid`, `/smart`, `/most-used`, `/recent` (`/recently-used`), `/name` | 临时调整应用布局和排序 |
| `/compact`, `/detail` (`/details`) | 临时调整剪贴板视图 |

搜索类命令可附查询，例如 `/web Qt Quick`。首次 Enter 打开工具，再按 Enter 提交或激活结果。
在无选区、输入法预编辑或模态窗口时，空输入框中的新一次 Backspace 会先退出工具，再逐个移除
临时选项；长按不会连续退出。关闭清除临时状态，不撤销已执行的动作。
