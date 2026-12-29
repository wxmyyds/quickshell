# 单窗口捕获验证

`clavis-window-preview` 是独立的 Wayland 窗口捕获工具，不启动 Clavis 服务，不更改 Dock 设置，
也不能替代 Dock 的分组和悬停交互验收。需要此工具时在 GitHub Actions 的 CMake 配置中启用
`CLAVIS_BUILD_WINDOW_PREVIEW_PROBE`。遵守[开发验证边界](../../docs/development-checks.md)。

## 选择隔离会话

仅在明确授权的测试会话内使用。枚举和捕获必须显式指定 `--display`；不要默认连接日常桌面。
将 `PROBE_DISPLAY` 设为测试合成器的实际 Wayland 连接名。先列出窗口，确认支持捕获，再用返回的
`identifier` 指定目标，不依据标题、应用 ID 或列表下标推断。

```bash
QT_QPA_PLATFORM=offscreen clavis-window-preview --display "$PROBE_DISPLAY" --list
QT_QPA_PLATFORM=offscreen clavis-window-preview --display "$PROBE_DISPLAY" --capture "$WINDOW_ID" --frames 10
```

图形预览使用 `--view IDENTIFIER`，图形程序自身的 `WAYLAND_DISPLAY` 也须指向测试会话。
`--fixture A` 和 `--fixture B` 可创建同一应用 ID 的独立测试窗口，`--static` 停止测试动画。
批处理只有显式指定 `--save PATH` 时才保存最后一帧。不要捕获或保存用户私有内容。

## 验收边界

- 需要 `wl_shm`、`ext_foreign_toplevel_list_v1`、`ext_foreign_toplevel_image_capture_source_manager_v1`
  和 `ext_image_copy_capture_manager_v1`。枚举成功不等于可捕获，需查看 `supported`。
- 用 `--alternate IDENTIFIER` 和 `--cycles COUNT` 检查重复切换、停止和重建。观察首帧延迟、帧数、
  总耗时和文件描述符变化，确认停止后没有活跃会话、旧画面或持续资源增长。
- 批处理退出码 0 表示完成，2 表示参数、连接、协议、捕获或保存错误，3 表示超时。
  `--timeout` 以毫秒计。静态窗口可能没有新帧，需结合已收到的帧数和退出原因判断。
- 捕获依赖合成器和应用提供新帧。窗口调整大小、关闭或连接中断时不得继续显示失效内容。
  遇到不支持的格式或变换时应报告不可用，不展示方向错误的图像。
