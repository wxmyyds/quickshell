# Material 3 Expressive 设计规范

新界面和改动涉及的控件遵循 Material 3 Expressive（MD3E）。优先复用共享控件及主题角色，
不为局部调整重写无关页面。文案和反馈见 [UI 规范](ui-guidelines.md)。

## 尺寸与形状

- 使用逻辑像素。跨组件的静态尺寸取自 `Metrics`，不乘全局缩放、Niri scale 或设备像素比。
  Qt/Wayland 负责映射到实际像素。设备像素比可用于边缘对齐、图像解码和栅格化分辨率，不改变逻辑布局。
- 圆角统一取自 `Appearance.rounding`。分组行的外角用 `group`、接缝用 `seam`，单行组保留完整外角。
  不再维护平行的圆角表。内容计算尺寸、着色器常量和局部特殊视觉值不强制抽成公共变量。
- 列表几何统一采用 `Appearance.list` 的触摸尺寸、最小行高、间距和图标槽。前导图标没有圆形底座；
  无图标时不保留空槽。单行标题和带副标题的行使用相应排版角色，标题与尾部控件各自对齐。
- 使用 `SettingsSection`、`SidebarSection`、`SegmentedColumn`、`SettingsRow`、`SliderRow` 和
  `CollapseArea` 组织设置。分组按可见内容计算，异步加载和折叠后更新；列表委托按模型中的位置
  和数量分组，不依赖实例创建顺序。折叠内容隐藏后不占用分组位置。

## 表面与描边

- 默认用色调区分页面、列表、卡片和选中项。列表项和卡片只填充背景，**新增描边须先获得用户明确同意**。
  优先通过间距、形状、选中态、状态层和语义颜色表达层级。
- 页面背景用 `surfaceContainer`，未选中行用实色 `surfaceBright`，选中项用
  `primaryContainer` 与 `onPrimaryContainer`。前导图标用 `onSurfaceVariant`。禁用状态使用统一透明度。
- 颜色统一取自 `Appearance.colors`。浅色和深色共用主题生成规则，不手写另一套调色板。仅允许在地图、
  壁纸、锁屏艺术和色彩预览等确需固定对比度的内容上集中定义特殊颜色。
- 不使用装饰性投影。确需表达层级时复用 `StyledRectangularShadow` 和 `Appearance.elevation`，
  不在每处重写阴影参数。

## 行与菜单交互

- 尾部下拉值用高亮文字，默认右对齐，与开关右缘对齐，不加箭头、框或下划线。独立字段可左对齐。
- 可操作的整行只执行一次动作。行自己的导航优先；否则点击行可打开对应下拉或切换开关。
  点击内部控件不重复触发；无动作的行保持被动。
- 菜单复用 `StyledMenu`、`StyledMenuItem` 和 `Appearance.menu`。整体是一个低层级圆角表面，
  不加外框；相邻项使用小接缝，选中项用 `tertiaryContainer` 与 `onTertiaryContainer`。
  选中标记与未选中项的前导图标共用对齐槽。按最宽内容计算宽度并限制在可用区域内。
- 从点击位置或触发控件展开，按可用空间调整位置。透明度与整体缩放随锚点变化，不以高度展开。
  Dock 气泡保留指向触发对象的尾部，内部选项遵守相同的选中和分组规则。

## 动效与图标

- 空间变化和颜色、透明度变化分别使用 `Appearance.animation` 中的空间与效果动效；菜单使用
  相应的打开、关闭参数。不要复制时长、缓动曲线或中途跳回初始位置。
- Material Symbols Rounded 通过 `MaterialSymbol` 展示，不用裸 `Text` 自行设置图标字体。
  无状态图标实心；双态图标开启或选中时实心，关闭或静音时空心。
- 相同状态在顶栏、锁屏、卡片和 Keystone 使用一致的图标。有线、无线信号强度、断开和加密状态
  应能区分。电池采用 Battery Android 系列；充电统一用 Bolt，不以满电图标代替。
