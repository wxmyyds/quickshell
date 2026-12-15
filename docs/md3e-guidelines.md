# MD3E 设计规范

本项目正在从 Material Design 3（MD3）迁移到 Material Design 3 Expressive
（MD3E）。本文件是统一设计约定的来源；修改 UI 时优先复用下述共享组件与 token，
避免新旧设计风格混用。未触及的页面保持现状，触及某页或组件时顺带对齐本规范，
逐步收敛，不做无关的全量重写。

## Shape and grouped lists

- **单一半径来源**：所有圆角使用 `Common/Appearance.qml` 的 `rounding.*`。
  `Common/Metrics.qml` 不再定义通用 corner token；新代码不得引用
  `Metrics.corner*`。`Appearance.rounding` 当前档位：
  `extraSmall=4`、`small=12`、`normal=17`、`large=23`、`extraLarge=28`、
  `veryLarge=30`、`group=16`、`seam=4`、`full=9999`。
- **分组列表（grouped list）**是设置区与列表区的默认形态：相邻同类行组成一组，
  **整组外角 `rounding.group`（16）、组与组之间以及行间接缝 `rounding.seam`（4）**。
  不再为每个列表项使用独立四角大圆角卡片。
- 分组行组件：`Widgets/common/SettingsRow.qml`（图标+标题+尾部操作）与
  `Widgets/common/SliderRow.qml`（图标+标题+滑块+尾部）。
- 分组引擎：`Widgets/common/SegmentedColumn.qml` 负责扫描并给行分配
  `segmentedIndex/segmentedCount`，由行的 `isGroupFirst/isGroupLast` 决定首/末行
  外角、其余内角。扫描必须自调度（`Qt.callLater`）以吸收懒加载行的创建时序，
  并清除不再属于任何分组的行的过期赋值。
- 列表委托必须把 `index`/`model.length` 通过 `segmentIndex`/`segmentCount`
  传给行（`modelSegmented`），使分组由数据模型驱动，不依赖 `children` 顺序。
- 展开/收起的内容子行用 `Widgets/common/CollapseArea.qml` 包裹；
  收起时 `segmentsVisible=false` 促使分组扫描在此断组。

### 行内值选择（dropdown value）

- 行尾下拉的值文本默认 `Text.AlignRight`，右缘与行内开关右缘对齐（同一
  `trailingSpace`）；需要左对齐的场景可显式传 `Text.AlignLeft`。
- 打开弹窗时值行本身不参与：值文本只是纯色（`colPrimary`）高亮，无箭头/方框/下划线。

### 行几何（MD3E ListItem）

行尺寸取自 androidx `ListItemDefaults` / `ListTokens`（触摸尺寸分支）与 KernelSU
`SegmentedList` 的无容器图标行，集中为 `Appearance.list`：

- 最小高度：单行 `oneLineHeight=56`，带 `supportingText` 双行 `twoLineHeight=72`。
- 内边距：左右 `leadingSpace/trailingSpace=16`，上下 `top/bottomPadding=10`，
  行内元素间距 `betweenSpace=12`。
- **前导图标槽** `leadingSlot=leadingIconSize`（24）：图标左缘在 `leadingSpace`（16），
  无图标的行不占槽，其标题从同一 x（16）开始，与有图标行的图标字形左缘对齐；
  图标为裸 `MaterialSymbol`（`leadingIconSize=24`，`colOnSurfaceVariant`），
  **不绘制圆形容器**（行自身承担表面）。`leading` 委托取 `Metrics.iconM`（24），
  居中落在同一槽内。
- 分组缝 `gap=2`（段间距），外角 `groupRadius=16`、内角 `seamRadius=4`。

## Elevation

- 层级优先通过 tonal surface 角色表达（`colLayer1..4` 来自
  `surfaceContainer*`），不默认叠加装饰性投影。
- 需要阴影时使用 `Widgets/common/StyledRectangularShadow.qml`，参数取
  `Appearance.elevation`（`blur`、`spread`、`lowOffset`/`elevatedOffset`、
  `low/elevated/strongShadowBlur`），不得在调用点硬编码新的阴影常数簇。

## Surfaces and outlines

- 列表项、设置行和卡片类表面的默认形态是**纯 tonal 填充**，颜色取列表项背景角色
  （`Appearance.colors.colLayer3` 及其 `colLayer3Hover` / `colLayer3Active` 状态层），
  **不绘制描边（border）**。层级和边界由填充色与留白表达，而不是边框线。
- 新增描边（`border.width > 0` / `border.color`）属于视觉决策，**必须先获得用户明确同意**
  才能加入；未经同意不得为“让轮廓更清楚”而给卡片、列表项或按钮加边框。
- 需要更强分隔时，优先调整 tonal 层级（`colLayer1..colLayer4`）或间距，而不是描边或投影。

## Menus (dropdowns)

All dropdown menus follow the KernelSU Material 3 Expressive menu contract
(`ExpressiveMenu` / `SegmentedList`, not the MIUIX set). Values are taken from
androidx `MenuDefaults`, `StandardMenuTokens` and `SegmentedMenuTokens` and are
centralised as `Appearance.menu`:

- **Container**: the popup itself is chromeless; a single menu group is the
  visible surface — `m3surfaceContainerLow`, outer corner
  `Appearance.rounding.group` (16dp), group vertical padding 2dp, no outline
  border. Keep the soft `Appearance.menu` shadow outside the clipped list.
  Measure the widest label with its icon/check slot and padding, then clamp
  the result to the available bounds.
- **Items**: min height 44dp, 12dp horizontal content padding, inset 4dp from
  the group edge (the `Menu` horizontal padding). First and last rows use
  12dp outer corners, with 4dp inner seams. Selected rows use 12dp corners and
  fill `tertiaryContainer` / `onTertiaryContainer` (not `secondaryContainer`).
  The selected row shows a leading check; an unselected row shows its leading
  icon in the same slot so text stays aligned.
- **Motion**: `DropdownMenuPopup` enters with opacity 0→1
  (`expressiveFastEffects`, 110ms) and scale 0.8→1 (`expressiveFastSpatial`,
  220ms), pivoting on the anchor corner via `calculateTransformOrigin`; exit is
  the reverse (scale 160ms, alpha 90ms). No height unfold and no slide. Timing
  is spring-derived (`Appearance.menu.open*Duration` / `close*Duration`) rather
  than the generic 350/150ms bezier tokens, which feel too slow.
- **Presence vs. inline value**: a standalone `SearchSelectMenuField` renders
  as plain text — the current value only (highlighted `colPrimary`), with no
  dropdown arrow, no box and no underline; empty shows the placeholder in
  `colSubtext`. Inline in a `SettingsRow` it is right-aligned as the row's
  trailing value; a full-width form field passes `valueAlignment:
  Text.AlignLeft` so the value reads as a field marker.
- **Whole-row activation**: in a `SettingsRow`, clicking anywhere in the row
  (outside a child control) opens the trailing select or toggles the trailing
  `StyledSwitch`. Child controls keep their own interaction; the row click and
  the switch/value never double-fire (the row `MouseArea` sits beneath them).
  Rows that set `interactive: true` keep routing the whole-row click to their
  `clicked` handler (navigation rows); with none of these the row is passive.
- **Anchored popup**: the menu opens with its top-left at the exact pointer
  press position (bottom-right if that would exceed the bounds), matching
  KernelSU's press-anchored `OffsetAnchoredExpressiveMenu`, rather than a
  fixed below/above placement.
- Shared components: `Widgets/common/StyledMenu.qml` +
  `StyledMenuItem.qml`; the custom combobox/list popups
  (`SearchSelectMenuField`, `SortableMultiSelectField`, `SplitMenuButton`, tray
  menu) mirror the same surface, corner and fill so menus read as one family.
- **Exception**: the Dock bubble menus (`DockBubbleSurface`) keep their anchored
  tail geometry; only their rows reuse the shared item styling.

## Color

- 全部颜色经由 `Appearance.colors` 的 M3 语义角色（`colOnSurface`、
  `colPrimaryContainer`、`colLayerN` 等）。禁止在 chrome 组件中写裸十六进制色。
- **颜色角色与 InstallerX-Revived MD3E 对齐**（`ui/page/main/widget/setting/*`，
  排除 `miuix/`）。角色映射：

  | 元素 | 角色 |
  | --- | --- |
  | 页面/ backdrop 背景 | `surfaceContainer` → `colLayer0`（`colLayer0Base` 指向 `m3surfaceContainer`；浅色为粉） |
  | 列表行/分组容器（未选中） | `surfaceBright` → `colLayer3`（`colLayer3Base` 指向 `m3surfaceBright`，实心非叠加） |
  | 列表行/分组容器（选中） | `primaryContainer` / `onPrimaryContainer` → `colPrimaryContainer` |
  | 行内图标（默认） | `onSurfaceVariant` → `colOnSurfaceVariant` |
  | 卡片 | `primaryContainer`/`tertiaryContainer`（按等级）、`tertiary` 提示卡 |
  | 菜单面 / 菜单选中 | `surfaceContainerLow` / `tertiaryContainer`+`onTertiaryContainer` |
  | 禁用不透明度 | `0.38`（行、滑块） |

  `Appearance.colors.colLayer3Base` 是行容器的唯一可调点；改回
  `surfaceContainerHigh` 即恢复旧视觉，无需逐个组件改。
- **配色生成（spec 2025）**：核心配色由内建原生引擎 `clavis-mcu` 生成，源码
  为 `third-party/material-color-utilities/`（官方 C++ 库 + 从官方 TypeScript 移植
  的 2021/2025 动态色规范）。图片解码后用量化+官方评分取种子，再按所选
  「色彩标准」（默认 **Spec 2025**，仅 TonalSpot/Neutral/Vibrant/Expressive 可用，
  其余风格固定回退 Spec 2021，与 InstallerX 一致）生成全部角色，结果与
  InstallerX/Android 动态色一致。不再依赖 `matugen`、Python
  或网络。生成脚本为 `scripts/theme/generate_theme_colors.sh`；种子与方案逻辑见
  `core/mcutool/`。核心明暗配色直接由引擎写入；外部模板复用同一次取色结果，
  模板失败独立报告，不重新读取壁纸或覆盖核心状态。
- **例外（固定叠加色）**：内容叠加在地图/壁纸/锁屏图像上的颜色、主题预览稿的
  模拟取色，需与图像保持稳定对比，不随主题变化。此类字面色应集中在该组件的
  `readonly property color` 中，不散落；新增前先确认确属该例外。

## Motion

- 时长与曲线取 `Appearance.animation.*`（源自 `Common/Animations.qml` 的
  expressive 曲线族）：空间变化用 `expressiveFast/Default/SlowSpatial`，
  颜色/淡入淡出用 `expressiveFast/Default/SlowEffects`。
- 交互过渡不再使用散落的 `duration: 180`、`easing.type: Easing.OutCubic`。
- **动效触发条件与表现**（共享组件当前行为）：

  | 组件 | 触发 | 表现 |
  | --- | --- | --- |
  | `SettingsRow` | 首次/末位分段变化、按下 | 四角半径在 `expressiveDefaultSpatial` 上形变；按下时四角变 `group` |
  | `SettingsRow` | hover / press / accented | 背景色在 `expressiveFastEffects` 上过渡 |
  | `SliderRow` | 分段变化 | 上/下角半径在 `expressiveDefaultSpatial` 上形变 |
  | `CollapseArea` | `expanded` 切换 | `implicitHeight` 与内容 `contentOffset` 在 `expressiveDefaultSpatial` 上展开/收拢，向下滑出、向上滑入 |
  | `SidebarFlickable` | 下拉松手回弹、刷新头高度 | 在 `expressiveDefaultSpatial` 上回落/收展 |

## Icons

- 图标统一走 `Components/MaterialSymbol.qml`（`Material Symbols Rounded`，
  可变轴 FILL/opsz）。禁止裸 `Text` + 字体族渲染图标。
- 无状态图标实心（`fill: 1`）；双状态图标「开/选中=实心，关/静音=空心」。
- 顶栏网络：有线 `settings_ethernet`，无线按信号分级，断开 `wifi_off`；
  加密网络使用带锁信号图标。

## Shared components

| 组件 | 职责 |
| --- | --- |
| `SettingsRow` | 分组列表行（图标/标题/尾部） |
| `SliderRow` | 分组滑块行 |
| `SegmentedColumn` | 分组扫描引擎 |
| `SettingsSection` / `SidebarSection` | 分区容器（标题外置 + `SegmentedColumn` 内容） |
| `CollapseArea` | 展开/收起子项容器 |
| `MaterialSymbol` | 统一图标渲染 |

## Migration status

本规范是目标态。当前已完成：分组行圆角单一来源、elevation token 收敛、
共享行/展开/侧栏回弹动效 expressive 化、快捷设置与空闲页迁移。

尚未迁移（后续按需收敛，非本轮阻断项）：Dock、Keystone、天气卡、锁屏艺术、
部分 ControlCenter 自定义卡中仍存在字面半径、字面动效时长与少量 chrome 字面色；
迁移时逐页对照本规范，不在单次改动中全量重写。
