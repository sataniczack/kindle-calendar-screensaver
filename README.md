# 日历屏保 · Kindle Calendar Screensaver

为 Kindle Paperwhite 4 制作的离线黑白日历屏保。保留原生锁屏和 KOReader 两种入口，共用同一套大字日历图片；正常阅读不需要联网，也不依赖后台服务器。

![大字日历示例](assets/calendar-preview.png)

## 这个版本适合谁

| 项目 | 范围 |
| --- | --- |
| 设备 | Kindle Paperwhite 4（第 10 代），1072 × 1448 |
| Kindle 固件 | 5.16.2.1.1（409754 002） |
| 测试基线 | KOReader v2026.07.1、LinkSS 0.25.N、KUAL |
| 日期包 | 2026-12-01 至 2036-11-30（含首尾），3653 张日图和 1 张到期提示 |
| 测试状态 | v1.7.1 装机和文件校验已通过；修复后的原生↔KOReader 交接和自然跨夜仍待真机确认 |

**v1.7.1 是面向已有 v1.7 基线的升级，不是新设备一键安装包。** 仓库不包含第三方插件、固件、越狱文件，以及对其他机型或固件的兼容声明。

## 已装 v1.7：升级和复测

1. 退出 KOReader，在 KUAL 选择关闭日历屏保并恢复原屏保，再接 USB。
2. 将 `plugin/` 下的 `native-daily-v4.sh`、`main.lua`、`config.xml` 和 `upgrade/` 下的安装器放在电脑同一个目录。也可运行 `python tools/make_upgrade.py calendar-v1.7.1-upgrade.zip` 生成升级包后解压。
3. 在该目录打开 PowerShell。把 `F:\` 换成实际 Kindle 盘符，先预检：

   ```powershell
   .\Install-KindleCalendarDual.ps1 -UsbRoot 'F:\'
   ```

   预检通过后，用同一命令加 `-Apply`。如提示 LinkSS、固件或旧版本不匹配，停止，不要跳过校验。安装器会备份三个被替换的文件；它不替换日期图片和 LinkSS，不读书籍内容。
4. 安全弹出，在 **KUAL → 日历屏保 → 启用日历屏保（原生与 KOReader 自动切换）** 点一次。分别从系统桌面和 KOReader 书页按电源键锁屏：预期立即出现当天日历，醒来返回之前的位置。KOReader 无需单独启用。
5. 如需恢复原屏保，在 KUAL 选择关闭。若需回退版本，先关闭日历屏保并退出 KOReader，再按[回退说明](docs/maintenance.md)恢复。

跨夜验收要在不按电源键、不打开保护盖的情况下看见新日期；然后按键确认回到同一阅读页。无需为了测试修改 Kindle 时钟。

## 日历包含什么

整月月历、农历与干支、二十四节气、月相、二十八宿、宜忌、节日倒数及年度进度。节日倒数按节日本身的日期计算，不代表中国大陆法定放假或调休安排。

## 源码与验证

- `plugin/`：原生及 KOReader 插件源码、KUAL 菜单和 LinkSS 接入片段。
- `tools/`：离线渲染、数据准备、逐图校验、升级包构建。
- `tests/`：电脑端模拟回归（Bash、texlua）；运行 `bash tests/run.sh`。测试脚本不放入升级包。
- [日期包生成、数据来源和回退](docs/maintenance.md) · [版本记录](CHANGELOG.md) · [闰日预览](assets/leap-day-preview.png)

本项目与 Amazon、KOReader 或 LinkSS 官方无关。

本仓库尚未声明开源许可证；公开可见不等于授权再分发。第三方依赖遵守各自的许可。

[发布附件说明](docs/release-assets.md)
