# 壁纸表面与 Niri 概览

Quickshell 分别渲染桌面壁纸（`clavis-wallpaper`）和概览背景（`clavis-overview-wallpaper`）。
概览按输出独立显示，不继承桌面的工作区、平铺列或侧栏视差。

## 图层规则

壁纸页的 Overview“设置”按钮可显式创建并接入 `clavis/layer-rules.kdl`：

```kdl
layer-rule {
    match namespace="^clavis-overview-wallpaper$"
    place-within-backdrop true
}

layout {
    background-color "transparent"
}
```

设置中心区分外部已满足的规则和 Clavis [托管片段](architecture/config-isolation.md#niri-托管片段)。
透明的工作区背景使窗口透明度和 X-Ray 模糊能作用于壁纸。只将概览表面放入 backdrop，
不要为普通桌面 `clavis-wallpaper` 启用 `place-within-backdrop`。

## 多显示器映射

个性化配置中的 `wallpaper` 和 `wallpaper.overview` 分别保存桌面和概览设置。两者都用
`monitorWallpapers` 和 `monitorFillModes` 记录各输出的壁纸和填充方式。

桌面取第一个已设置的路径：

1. 启用按显示器设置时，取当前输出的壁纸；
2. 启用按明暗模式设置时，取当前模式的浅色或深色壁纸；
3. 取全局桌面壁纸。

选择“使用桌面壁纸”时，概览沿用上述结果。使用独立壁纸时，概览先查当前输出的概览壁纸
（须启用概览的分屏设置），再查全局概览壁纸。两者均未设置时才使用桌面结果。
