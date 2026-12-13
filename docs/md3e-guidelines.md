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

## Elevation

- 层级优先通过 tonal surface 角色表达（`colLayer1..4` 来自
  `surfaceContainer*`），不默认叠加装饰性投影。
- 需要阴影时使用 `Widgets/common/StyledRectangularShadow.qml`，参数取
  `Appearance.elevation`（`blur`、`spread`、`lowOffset`/`elevatedOffset`、
  `low/elevated/strongShadowBlur`），不得在调用点硬编码新的阴影常数簇。

## Menus (dropdowns)

All dropdown menus follow the KernelSU Material 3 Expressive menu contract
(`ExpressiveMenu` / `SegmentedList`, not the MIUIX set):

- **Surface**: `Appearance.m3colors.m3surfaceContainer`, outer corner
  `Appearance.rounding.extraSmall` (4dp), no outline border; depth from tonal
  color only.
- **Items**: 48dp row, 12dp horizontal padding, `Appearance.rounding.extraSmall`
  corner; selected row uses `secondaryContainer` / `onSecondaryContainer` and a
  trailing check (the trailing slot keeps the leading icon column aligned).
- **Motion**: expand/collapse as opacity + a 0.95→1 scale, both on
  `Appearance.animation.expressiveFastEffects` / `expressiveFastSpatial`.
- Shared components: `Widgets/common/StyledMenu.qml` +
  `StyledMenuItem.qml`; the custom combobox/list popups
  (`SearchSelectMenuField`, `SortableMultiSelectField`, `SplitMenuButton`, tray
  menu) mirror the same surface, corner and fill so menus read as one family.
- **Exception**: the Dock bubble menus (`DockBubbleSurface`) keep their anchored
  tail geometry; only their rows reuse the shared item styling.

## Color

- 全部颜色经由 `Appearance.colors` 的 M3 语义角色（`colOnSurface`、
  `colPrimaryContainer`、`colLayerN` 等）。禁止在 chrome 组件中写裸十六进制色。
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
