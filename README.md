# 日历屏保 · Kindle Calendar Screensaver

为 Kindle Paperwhite 4 制作的离线黑白日历屏保。原生 Kindle 与 KOReader 共用一套大字日历。安装后不需要 Wi-Fi、电脑或服务器常开。

![大字日历示例](assets/calendar-preview.png)

## 下载：按当前设备状态选择

- **从未安装过日历屏保**：在 [v1.7.1 预览版下载页](https://github.com/sataniczack/kindle-calendar-screensaver/releases/tag/v1.7.1) 查找 `Kindle-Calendar-v1.7.1-OneClick-Windows-PREVIEW.zip`。这是 Windows 首次安装包，内含十年日期，不用先装旧版。若 Assets 未列出此 ZIP，说明附件尚未发布；不要下载 `Source code` 代替。
- **已装日历屏保 v1.7**：选 `kindle-calendar-v1.7.1-upgrade.zip`，看下方「从 v1.7 升级」。不要用一键包覆盖。
- **已装 v1.7.1**：不用重装。单独的 `kindle-calendar-date-pack-2026-2036.zip` 只有图片与校验清单，不是安装包。

## 安装前先核对

| 项目 | 必须满足 |
| --- | --- |
| Kindle | Paperwhite 4（第 10 代），1072 × 1448 |
| 固件 | **5.16.2.1.1（409754 002）**。机型或固件不同请勿尝试。 |
| 已有组件 | **KUAL、KOReader、校验匹配的 LinkSS 0.25.N**；KOReader 测试基线为 v2026.07.1。安装包不会安装这些组件或改固件。原厂未改装设备不能直接用。 |
| LinkSS | 普通静态屏保模式，只保留一个可用 PNG 屏保槽。不支持书封、最后一屏、随机或实验模式。若预检不通过，不要强行覆盖。 |
| 电脑与空间 | Windows；用 USB 数据线连接，资源管理器能看到 Kindle 盘符。Kindle 至少留 **270 MiB**；Windows 也要有空间完整解压。 |
| 测试状态 | Windows 模拟首次安装、逐图校验、卸载及故障回退已通过；尚未在另一台未装日历的 Kindle 上验证首次安装。v1.7.1 修复后的自动交接和自然跨夜仍待实机确认。 |

## 首次安装：Windows 一键包

1. 把 ZIP **完整解压到电脑**，不要在压缩包预览里运行程序，也不要把 ZIP 直接复制到 Kindle。若发布页有该文件的 SHA-256 清单，可先用 PowerShell 的 `Get-FileHash -Algorithm SHA256 文件名` 对照。
2. 在 Kindle 上退出 KOReader，再接 USB。一次只连接一台 Kindle。双击 `Install-Calendar.exe`，核对识别到的盘符和固件。
3. 输入 `I` 然后回车。看到「安装并校验完成」后再安全弹出并拔线。安装器会备份原 LinkSS 脚本、校验日期图片，不读书籍。报错时停下并保留提示，不要跳过校验或关闭安全防护；本预览版安装器未做代码签名。

## 装好后怎么用

1. **启用一次**：在 Kindle 打开 **KUAL → 日历屏保 → 启用日历屏保（原生与 KOReader 自动切换）**。首次用这个选项，不选「启用补画版（备用）」。KOReader 里不用再开一次。
2. **日常锁屏**：在 Kindle 系统界面按电源键锁屏，预期立即显示当天日历。再按一次唤醒；随后进入 KOReader 打开一本书，同样锁屏，确认显示日历且唤醒能回到同一页。
3. **跨日更新**：日期按北京时间（UTC+8）切换。保持 Kindle 时间准确，不要为了测试调时钟。次日可以先不按键、不打开保护盖，直接看屏幕是否变成新日期；随后再唤醒检查是否回到原页。
4. **恢复原屏保**：在 **KUAL → 日历屏保 → 关闭并恢复原屏保**。如需彻底移除一键版，先关闭、退出 KOReader，再接 USB，运行同一个安装器输入 `U`。原 LinkSS 脚本会还原，日历和日志移到隔离备份，不删除书籍。
5. **没显示？** 先确认已安全弹出、日期正确、启用的是自动切换。若原生能显示、KOReader 不显示，请报告是在哪个界面锁屏、唤醒是否回到原页，别重复安装。

## 从 v1.7 升级

1. 退出 KOReader，在 KUAL 关闭日历屏保并恢复原屏保，再接 USB。解压升级包，在该目录打开 PowerShell。
2. 将示例盘符换成实际 Kindle 盘符，先运行预检：

   ```powershell
   .\Install-KindleCalendarDual.ps1 -UsbRoot 'F:\'
   ```

3. 通过后用同一命令加 `-Apply`；旧插件文件会备份，不替换日期包或 LinkSS。安全弹出后按上面的「装好后怎么用」操作。要退回 v1.7，参见[回退说明](docs/maintenance.md)。

## 日历内容与日期范围

2026-12-01 至 2036-11-30（含首尾），3653 张日图和 1 张到期提示。包含月历、农历与干支、节气、月相、二十八宿、宜忌、节日倒数及年度进度。倒数按节日当天计算，不代表放假或调休。

## 源码与维护

- `plugin/`：原生及 KOReader 插件源码、KUAL 菜单和 LinkSS 接入片段。
- `tools/`：日期图渲染、数据准备、逐图校验及升级包构建。
- `tests/`：电脑端模拟回归，运行 `bash tests/run.sh`（Bash、texlua）。测试脚本不随安装包分发。
- [日期包生成、数据来源和回退](docs/maintenance.md) · [版本记录](CHANGELOG.md) · [闰日预览](assets/leap-day-preview.png)

本项目与 Amazon、KOReader 或 LinkSS 官方无关。仓库尚未声明开源许可证；公开可见不等于授权再分发。第三方依赖遵守各自许可。
