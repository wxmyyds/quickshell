# 壁纸表面与 niri overview

Clavis 将普通桌面壁纸和 niri overview 背景视为两个独立表面，均由
Quickshell 渲染。运行结构为：

```text
Quickshell
├── Background: clavis-wallpaper
└── Background: clavis-overview-wallpaper
```

overview 表面按输出独立创建，不继承桌面的工作区、平铺列或侧边栏视差。

## niri layer rule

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

设置中心读取有效 include 链；外部已满足规则与 Clavis 托管接入分别显示。
首次启动与打开页面不写配置，只有点击“设置”才创建缺失片段并追加 include。

透明的 workspace 背景是 backdrop 与窗口透明/模糊效果正常共存的必要条件。
如果保持 niri 默认的不透明背景色，kitty 的 `background_opacity` 仍会生效，
但其后方只会露出不透明的 workspace 背景；xray blur 也无法采样桌面壁纸。

不要对普通桌面 namespace `clavis-wallpaper` 使用
`place-within-backdrop`。

重新加载 niri 配置后运行：

```bash
niri msg layers
```

确认 overview 表面的 namespace 为 `clavis-overview-wallpaper`，并且规则已匹配。

## 多显示器映射

桌面映射保存全局壁纸、`monitorWallpapers` 和
`monitorWallpaperFillModes`。overview 另存全局壁纸、
`overviewMonitorWallpapers` 和 `overviewMonitorFillModes`。

overview 使用独立壁纸时按以下顺序解析：

1. 当前输出的 overview 壁纸；
2. 全局 overview 壁纸；
3. 当前输出的桌面壁纸；
4. 全局桌面壁纸。

选择“使用桌面壁纸”时直接读取 Clavis 的原始桌面壁纸路径。
