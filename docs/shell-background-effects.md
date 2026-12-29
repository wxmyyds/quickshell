# Shell 背景透明与模糊

背景透明度只改变 Clavis 窗口的外层背景，不额外降低文字、图标、图片、按钮或内部卡片的
不透明度。模糊需要合成器支持 `ext-background-effect`，并允许全局模糊。Clavis 不接管全局
`blur` 设置；用户关闭全局模糊时，提交局部区域也不会产生模糊效果。

在设置中心的“显示 → 效果”中显式接入 `clavis/effects.kdl`。若实际主配置中尚未引入该片段，
Clavis 会添加 `include "clavis/effects.kdl"`。已有 include 和备份规则见 [Niri 托管片段](architecture/config-isolation.md#niri-托管片段)。

开启“仅模糊壁纸”时使用 Niri 默认的 X-Ray 行为。关闭时只为 Clavis 的 Shell 表面、设置窗口和
文件选择器指定 `xray false`。不强制开启模糊，不匹配壁纸、概览、锁屏、截图选区或输入捕获表面。
模糊区域应跟随可见边缘，面板关闭后不得残留。概览背景另见[壁纸表面](wallpaper-backends.md)。
