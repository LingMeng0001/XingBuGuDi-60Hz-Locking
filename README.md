# Xing Bu Gu Di 60Hz Locking

星布谷地（com.miHoYo.Planet）帧率锁定模块。

通过定时覆写游戏本地配置文件 `com.miHoYo.Planet.v2.playerprefs.xml` 中的
`GeneralLocalData_22_v1` 内 `key 20` 字段值，将帧率锁定在 60Hz。

---

## 功能

| 项目 | 说明 |
|---|---|
| 目标应用 | `com.miHoYo.Planet` |
| 目标文件 | `/storage/emulated/0/游戏/星布谷地/com.miHoYo.Planet.v2.playerprefs.xml` |
| 修改字段 | `GeneralLocalData_22_v1` → `key 20` |
| 写入值 | `1`（60Hz） |
| 触发方式 | 进程检测 + 定时轮询 |

## 工作逻辑

```
空闲状态（每 10 秒检测一次进程）
        │
        ├─ 检测到游戏进程启动
        │       │
        │       ├─ 立即写入配置 1 次
        │       │
        │       └─ 每 300 秒写入 1 次（内部 5 秒分段轮询）
        │
        ├─ 检测到进程退出
        │       │
        │       └─ 等待 5 秒 → 写入 1 次 → 回到空闲状态
```

运行期间采用 5 秒分段轮询，进程退出后最多 5 秒内即可感知，避免长时间 sleep 造成的响应延迟。

## 架构

```
planetprefs/
├── META-INF/com/google/android/
│   ├── update-binary          安装入口
│   └── updater-script
├── lib/core/v1/
│   ├── service.sh             核心引擎
│   └── watchdog.sh            进程守护
├── assets/
│   └── prefs.xml              配置模板
├── module.prop                模块信息
├── service.sh                 启动入口（路径解析 + exec 引擎）
├── config.conf                外部配置
├── customize.sh               安装校验与权限设置
└── uninstall.sh               卸载清理
```

入口脚本仅负责路径解析并交由引擎执行，实际逻辑集中于 `lib/core/v1/service.sh`，
参数全部外置于 `config.conf`。

## 守护机制

`watchdog.sh` 每 30 秒检查一次：

1. 引擎进程是否存在，不存在则重新拉起
2. 心跳文件 `/data/local/tmp/planetprefs_beat` 是否超时（阈值 150 秒），超时则强制重启引擎

引擎每轮循环更新一次心跳文件。

## 兼容性

| 项目 | 支持情况 |
|---|---|
| KernelSU（LKM 模式） | 支持 |
| Magisk v20.4+ | 支持 |
| Android 版本 | 8.0+ |
| 依赖 | 纯 shell，无二进制依赖 |

已在 RedMagic NX809J（Android 15 / RedMagicOS 10.0.12）实测通过。

## 安装

### KernelSU

下载 Release 中的 `XingBuGuDi_60Hz_Locking_v1.0.zip`，在 KernelSU 管理器中安装，
或使用命令行：

```sh
ksud module install XingBuGuDi_60Hz_Locking_v1.0.zip
```

安装完成后重启设备生效。

### Magisk

通过 Magisk 管理器刷入同一 zip 包。

## 配置

全部参数位于 `/data/adb/modules/planetprefs/config.conf`：

| 参数 | 默认值 | 说明 |
|---|---|---|
| `PKG` | `com.miHoYo.Planet` | 目标应用包名 |
| `GAME_DIR` | `/storage/emulated/0/游戏/星布谷地` | 配置目录 |
| `PREFS_NAME` | `com.miHoYo.Planet.v2.playerprefs.xml` | 目标文件名 |
| `SRC_REL` | `assets/prefs.xml` | 写入源模板 |
| `INTERVAL_REPLACE` | `300` | 运行期间写入周期（秒） |
| `STEP` | `5` | 轮询步长（秒） |
| `INTERVAL_IDLE` | `10` | 空闲检测间隔（秒） |
| `DELAY_AFTER_EXIT` | `5` | 退出后延迟写入（秒） |
| `LOGMAX` | `262144` | 日志大小上限（字节） |
| `WD_CHECK` | `30` | 守护检查间隔（秒） |
| `WD_STALE` | `150` | 心跳超时阈值（秒） |
| `BACKUP_ENABLE` | `0` | 写入前是否备份 |
| `BACKUP_KEEP` | `5` | 备份保留数量 |

修改配置后需重启设备或手动重启引擎。

## 日志

| 路径 | 内容 |
|---|---|
| `/data/local/tmp/planetprefs.log` | 引擎运行日志 |
| `/data/local/tmp/planetprefs_watchdog.log` | 守护进程日志 |

日志超过 256KB 时自动轮转为 `.old` 文件。

## 管理命令

```sh
# 查看引擎日志
cat /data/local/tmp/planetprefs.log

# 暂停替换（模块继续运行但不写入）
touch /data/adb/modules/planetprefs/disable

# 恢复替换
rm /data/adb/modules/planetprefs/disable

# 手动启动引擎
sh /data/adb/modules/planetprefs/service.sh

# 停止所有进程
pkill -f lib/core/v1/service.sh
pkill -f lib/core/v1/watchdog.sh
```

## 卸载

通过 KernelSU 或 Magisk 管理器卸载模块，或手动执行：

```sh
sh /data/adb/modules/planetprefs/uninstall.sh
rm -rf /data/adb/modules/planetprefs
```

## 说明

本模块仅修改游戏本地配置文件，不涉及进程注入、内存修改或 APK 重打包。

游戏内帧率上限受服务端机型档位控制，本模块覆盖的 `key 20` 字段作用于客户端配置层。
实际帧率表现与设备型号、系统调度策略相关。
