# 维护说明

## 日期包生成

在 Linux 上使用 Python 3.12、仓库锁定的 Python 依赖和 Noto Sans CJK Regular/Bold TTC 字体。字体文件由用户从系统包或字体上游获取，仓库不附带二进制字体。

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install -r tools/requirements.txt
python tools/fetch_data.py
python tools/build_pack.py preview ./preview-output
python tools/build_pack.py build ./date-pack-ten
python tools/build_pack.py verify ./date-pack-ten
```

字体路径可用 `--font` 和 `--bold` 指定。原版日期包使用的字体摘要记录于 `tools/data/sources.json`。渲染差异可能来自字体和 PNG 编码器版本，重建包不承诺逐字节一致。

生成结果是图像以及 `manifest.json`。设备版还需要 `files.sha256` 以及与原生脚本和 KOReader 插件一致的索引摘要。**不要直接用自行生成的目录覆盖设备安装包**；修改日期边界或重建后应同时更新两个插件的日期校验、索引摘要和安装器摘要，再做窗口边界、闰日、锁屏、唤醒和跨日实测。已装十年包的运行时索引摘要为 `578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423`。

## 数据与第三方组件

- [香港天文台：公历与农历对照表](https://www.hko.gov.hk/en/gts/time/conversion1_text.htm)及 [DATA.GOV.HK 数据集](https://data.gov.hk/en-data/dataset/hk-hko-rss-gregorian-lunar-calendar-conversion-table)：用于核对农历日、闰月和节气。下载脚本用摘要锁定来源文件，不在仓库镜像整份表格。
- [USNO Astronomical Applications API](https://aa.usno.navy.mil/data/api)：用于交叉核对五天的月面照明百分比。仓库仅含日期与百分比，不上传请求位置或原始响应。
- [lunar-python](https://github.com/6tail/lunar-python)、[PyEphem](https://rhodesmill.org/pyephem/)、[Pillow](https://pillow.readthedocs.io/)和 [Noto CJK](https://github.com/notofonts/noto-cjk)：独立依赖，从各自上游获取，遵守各自许可。
- [KOReader](https://github.com/koreader/koreader)：仓库插件依赖其接口，未复制 KOReader 源码。LinkSS、KUAL 以及 Kindle 固件均不随仓库或升级包分发。

## 运行与回退

原生锁屏使用现有 LinkSS 的屏保显示流程；KOReader 前台时使用自己的显示流程。两个模式共享日期包，只有当前模式处理跨日唤醒，且不会覆盖无关硬件闹钟。KOReader 模式以实时前灯状态而非保存亮度判断是否适合后台刷新。

如升级后需回到 v1.7：在 KUAL 关闭并恢复原屏保，退出 KOReader，重新接 USB。从安装目录的 `backup-v1.7-*` 找到本次备份。将 `native-daily-v4.sh`、`config.xml` 还原到 Kindle 的 `extensions/calendar-native-control/`，将 `main.lua` 还原到 `koreader/plugins/calendardatecontrol.koplugin/`，然后安全弹出。不要替换用户书籍、日期包或 LinkSS。仅需停止显示时，用 KUAL 关闭即可，不必回退文件。
