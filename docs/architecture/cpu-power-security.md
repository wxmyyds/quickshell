# CPU 功耗读取边界

CPU 使用率不需要额外授权。受保护的 Intel RAPL 能量计数器可能需要管理员显式授权。
Shell 只消费[系统监测数据](../sysmon-schema-v1.md)，不请求 sudo，也不自行修改设备权限。
可用以下命令单独查看指标和错误：

```bash
clavis-sysmon cpu --format json
clavis-sysmon snapshot --format json --modules cpu,system,memory
```

没有可用传感器时不提供功耗值。已发现的计数器读取失败时，区分权限不足和其他读取错误，
不把不可用值当作零，也不停止其他指标的采集。

Arch 包的[授权和撤销](../installation.md#explicit-choices)须由管理员执行。`CAP_DAC_READ_SEARCH`
可绕过文件读取和目录搜索权限检查，因此只授予包管理器拥有的 `/usr/lib/clavis/clavis-cpu-power`，
不授予采样器或 Shell。该工具不接受调用方传入的路径，只读取 RAPL 能量及其计数范围。
采样器使用安装时指定的完整路径，不通过 `PATH` 选择受限工具。
