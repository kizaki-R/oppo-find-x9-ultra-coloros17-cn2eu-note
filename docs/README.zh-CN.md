**Language / 语言切换**：[繁體中文（台灣）](../README.md) | **简体中文** | [English](README.en.md) | [日本語](README.ja.md) | [Español](README.es.md)

# OPPO Find X9 Ultra（PMA110 → CPH2841）ColorOS 17 解 BL、CN2EU 17.0.1.200 国行转欧版、ARB 校验与 Root 防砖指南

记录国行 **OPPO Find X9 Ultra（`PMA110` / ColorOS 17）** 通过 `x9u-gbl-chainload-app`（含 `17.0.1.200` 选用 `v0.4.2` 与 Shizuku 权限监控设置）解锁 Bootloader、使用 OrangeFox R12 转欧版 **`CPH2841_17.0.1.200`**（避开第 5 步误刷 `abl` 与第 7 步黑屏）、进行 **MBN v7 ARB=0 实测比对**，以及刷入 **SukiSU Nova Root** 并在全量包 OTA 后保留 Root 与 GBL 的实战清单。

[![Release](https://img.shields.io/github/v/release/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note?label=Release)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) ![Target](https://img.shields.io/badge/Target-PMA110%20%E2%86%92%20CPH2841-blue) ![ColorOS](https://img.shields.io/badge/ColorOS-17.0.0.106%20%E2%86%92%2017.0.1.200-brightgreen) ![KSU Module](https://img.shields.io/badge/KSU%20Module-Experimental%20%2F%20Sandbox--Verified-orange) [![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](../LICENSE)

> **声明**：本文档仅记录实际在单台硬件与公开源代码上验证过的事实、检验方法与踩坑风险，不保证适用于其他机型、Project ID、内核版本或未来官方更新。底层分区操作存在硬砖与数据永久清除风险，请在完成完整备份与前置验证后自行评估操作。

---

## 1. 实测环境与已验证边界

### 1.1 实机硬件与固件起点 / 终点

| 项目 | 初始状态（国行 CN） | 转换后状态（欧版 EU） |
|---|---|---|
| 机型 / 代号 | `PMA110` / `OP61BDL1` | `CPH2841`（`CPH2841EEA`）/ `OP627CL1` |
| Project ID (`ro.boot.prjname`) | `25021` | `25021`（硬件不变） |
| 系统版本 | `PMA110_17.0.0.106(CN01)` | `CPH2841_17.0.1.200(EX01)` |
| OTA Build | `PMA110_11.C.20_1200_202610051630` | `CPH2841_11.C.12_1120_202611051006` |
| 安全补丁 | `2026-09-01` | `2026-11-01` |
| 内核版本 | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` |
| 活动槽位 | `_b` | `_a`（由 CN2EU 脚本切换） |
| 物理 `super` 分区 | `19,671,285,760` bytes（`0x494800000`） | `20,451,426,304` bytes（由脚本扩展） |
| MBN v7 ARB 索引 (`xbl_config`/`xbl`/`abl`) | `0`（ARB 0） | `0`（ARB 0） |
| Bootloader 状态 | `locked` / `green` → 解锁后 `unlocked` / `orange` | `unlocked` / `orange`（保留 `16.0.6 ABL` + `gbl-chainload 2.3.4`） |
| Root 方案 | SukiSU Nova `v3.0.0` (LKM on `init_boot_b`) | SukiSU Nova `v3.0.0` (LKM on `init_boot_a`) |

### 1.2 验证状态分级

- **已在实机完整验证**：
  - `x9u-gbl-chainload-app v0.3.4`（Shizuku + `CVE-2026-98260`）获取临时 root 并写入双槽 `abl` 与 `efisp`
  - `gbl-chainload 2.3.4` 执行 `fastboot flashing unlock` 并重启验证持久解锁（`unlocked: yes`、`ro.boot.flash.locked=0`）
  - 双槽刷入 `OrangeFox-R12.0-Unofficial-lighthouse.img` (`v1.1`)
  - ADB Sideload 刷入 `Recovery Flasher F9U CN2EU 17.0.1.200.zip`（保留 `abl`、扩展 `super`、重进 Recovery 格式化、成功进入 `CPH2841_17.0.1.200`）
  - 欧版 `init_boot_a` LKM 修补与刷写
- **仅完成源代码 / 沙盒 / 单元测试（尚未在目标机实机点击执行）**：
  - 自制 OTA ABL 保护 KSU 模块（`X9U OTA Keep ABL / GBL Guard v1.0`）：已通过 10 组主机正负向测试与 Android `mksh` + `Toybox` 沙盒对抗测试，尚未经过一次真实欧版 Full OTA 实机验证。
- **仅完成资料调查（未实机套用）**：
  - `gbl-chainload mode-2` 针对 `17.0.1.200` 重建 `efisp` 假回锁与 PIF / Tricky Store 模块配置。
  - 转欧版后干净回锁（`fastboot flashing lock`）。

### 1.3 `x9u-gbl-chainload-app` 解锁内核支持对照（含 CN `17.0.1.200`）

依据上游 `koaaN/x9u-gbl-chainload-app` 最新 `README.md`（`v0.4.2`，2026-12-05）与 XDA `4812001` #17 社区实测，三组支持白名单如下（Project ID 硬门槛均为 `25021` / `25022` / `25211`）：

| 系统版本 | 必须精准匹配的 Kernel (`uname -r`) | 临时 Root 后端 | 最低 App 版本 | 验证来源 |
|---|---|---|---|---|
| ColorOS 16 (`PRE 16.0.10.600`) | `6.12.58-android16-6-g7704a1ae279b-ab15213644-4k` | 原 `preload`（免 Shizuku） | `v0.2.1+` | 上游文档 / XDA |
| ColorOS 17 (`17.0.0.106`) | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | Shizuku + `CVE-2026-98260` | `v0.3.4+` | **本机实测通过** |
| ColorOS 17 (`17.0.1.200`) | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` | Shizuku + `Shark-en`（受限 broker 移交） | **`v0.4.2`** | 上游文档 / XDA `4812001` #17 |

> 注意：若设备内核字符串不在上表内，App 会直接拒绝执行；已升至 CN `17.0.1.200` 的设备请务必下载 `v0.4.2`（旧版 `v0.3.4` 会报 `Kernel mismatch`）。

---

## 2. 探索过程中发现的高危风险与踩坑总览

### 2.1 致命风险

1. **ColorOS 17 直接刷 ColorOS 16 转区包 → 硬砖 / 第 7 步黑屏**：ColorOS 17 来源机只能使用对应 **ColorOS 17 转区包**（如 `CN2EU 17.0.1.200`），且刷前务必比对双方 `xbl_config`/`xbl`/`abl` 的 ARB 索引。
2. **CN2EU 第 5 步「Flash ABL?」误选 YES → 失去 GBL / 无法进 Fastboot**：ADB Sideload 画面有时不自动滚动，第 4 步按一次 `Vol+` 后停 1–2 秒，第 5 步务必按 **`Vol- (NO)`** 确认显示 `Keeping the current ABL`。
3. **跳过第 7 步（Reboot Recovery）直接进系统或格式化**：修改 GPT 扩展 `super` 后，必须先 **Reboot Recovery** 刷新分区表，再 **Format Data**，最后再进系统。
4. **未完整还原官方固件即执行 `fastboot flashing lock`**：保留 OrangeFox、Root 补丁或 `efisp` GBL 直接上锁必卡开机。

### 2.2 常见实战陷阱

- **CN 与 EU 物理 `super` 容量不同**：国行 `19,671,285,760` B vs. 欧版 `20,451,426,304` B，不可直接在未扩容国行机上刷普通 Fastboot 区域包。
- **GBL `v2.3.4` 执行 `fastboot flashing unlock` 不弹确认框**：输出 `WARNING: data wipe skipped`，需查 `fastboot oem device-info` 确认 `Device unlocked: true` 并 `fastboot reboot bootloader` 重进刷新为 `unlocked: yes`。
- **ColorOS 17 Shizuku 障碍**：需在开发者选项关闭「权限监控」或开启「停用系统优化」；若系统键盘被通知栏配对框遮挡，可直接用有线 ADB 启动 `libshizuku.so` 或 `adb shell input text`。
- **OrangeFox R12 注意事项**：开启 Sideload 前取消勾选 `Reflash OrangeFox after flashing a ROM`；严禁从内部存储（`/sdcard`）刷转区 ZIP，仅可用 `adb sideload` 或 USB OTG。
- **KSU / SukiSU 安全模式误触**：开机误触音量下键会进入安全模式并隐藏模块安装按钮，正常重启一次即可恢复。

---

## 3. 刷机前必做的「零猜测」检验清单

1. **实机版本与槽位核对**：通过 `adb shell uname -a` 与 `getprop` 核对 `ro.boot.prjname`、内核完整字符串、`ro.boot.slot_suffix` 与锁状态。
2. **源码与 APK 校验**：核对官方 Release `SHA256SUMS` 并审阅关键脚本权限。
3. **原机关键分区只读备份**：备份 `xbl_a/b`、`xbl_config_a/b`、`abl_a/b`、`efisp`、`recovery_a/b`、`persist`、`modemst1/2`、`fsg`、`fsc`、`oplusreserve1` 并生成 `SHA256SUMS.txt`。
4. **Qualcomm MBN v7 ARB 实测比对**：解析 `xbl_config`/`xbl`/`abl` 的 ELF Hash Segment（`((p_flags >> 24) & 7) == 2`），核对 Metadata v2/v3 `+8` 处 `anti_rollback_version` 与 `+136` 处 `oem_id` (`0x51`)，确保 `目标包 ARB >= 本机 ARB`。
5. **转区 ZIP 与 `super.img` 预检**：审阅 `update-binary`，确认 `super.img` 在 ZIP 内为 `STORED` (`compress_type == 0`)，Sparse Magic `0xed26ff3a` 且展开大小精确等于 `20,451,426,304` bytes。
6. **`init_boot.img` 与 Fastboot 三重核对**：确认 `8 MiB`、`ANDROID!` Header v4、`kernel_size == 0`、修补后含 `kernelsu.ko` 与匹配 `vermagic`；刷前核对 `unlocked == yes`、`current-slot` 与 `partition-size:init_boot_<slot> == 0x800000`。

---

## 4. 转欧版后路线选择与未来 OTA 注意事项

### 4.1 路线 A：保持解锁 + Root（作者本机采用）
- 确认活动槽位（转完为 `_a`），修补欧版官方 `init_boot.img` 刷入 `init_boot_a`，电脑保留官方 `init_boot.img` 救命备份。
- Play Integrity 方向（未实测）：`gbl-chainload mode-2` 针对 `17.0.1.200` 重建 `efisp`，或软件层 SukiSU Umount + Zygisk + `PlayIntegrityFork` + `Tricky Store`。

### 4.2 路线 B：干净回锁（XDA 社区实测整理，作者本机未实测）
> **高危警告**：少做任一步直接上锁必卡开机；回锁后若升级到未收录漏洞的新内核将可能无法再解锁。
1. 刷回同版本欧版官方 `init_boot`、`recovery_a/b`、`abl_a/b`。
2. 执行 `fastboot erase efisp`。
3. 执行 `fastboot flashing lock` 并于官方 Recovery 完成 Format Data 后重启。

### 4.3 保留 Root + GBL 的全量包 OTA 顺序
1. 跑完欧版全量包 OTA（100% 提示重启时**切勿点重启**）。
2. 在 SukiSU / KSU 点 **安装 → 安装到未启用槽位（Install to Inactive Slot）**。
3. 在模块页对 **X9U OTA Keep ABL** 点 **执行（Action）**，确认 `ABL_VERIFY_OK` 与 `EFISP_PE_HEADER_OK`。
4. 重启切换至新槽（若新槽进不去，Android A/B 自动回退旧槽，或进 GBL `fastboot set_active <旧槽> && fastboot reboot`）。

### 4.4 未来系统更新 Checklist
- 关闭开发者选项中的「自动系统更新」；仅使用欧版**全量包（Full OTA）**，绝不点增量小包。
- 跨大版本（如未来 ColorOS 18）先观望社群实测并核对 ARB 与 `xbl ↔ abl` 兼容性。
- 若启用 `mode-2` 假回锁，每次 `vbmeta` 变动均需重建对应 `efisp`。

### 4.5 底层保护脚本（`action.sh`）防误操作 / 容错设计检验
已针对以下 6 项底层隐患完成加固与沙盒对抗验证：`mksh` 32-bit 有符号整数溢出防护、`blockdev --getro` + `blockdev --flushbufs` + `drop_caches` 防止 Page Cache 读回假阳性、1 MiB 补零 4K 对齐写入消除尾端残留、Fail-Closed MBN v7/v8 `ARB=0` 闸门、原子目录重入锁与 `/data/local/tmp` symlink/TOCTOU 防护、`head -c` 防短读与 `conv=fsync` 备份落盘。

---

## 常见问题 FAQ

### Q1：国行 ColorOS 17（`PMA110`）能直接刷 ColorOS 16 的 CN2EU 转区包吗？
**不能，会硬砖或第 7 步黑屏。** ColorOS 17 必须使用对应的 ColorOS 17 转区包（如 `CN2EU 17.0.1.200`），且刷前务必比对双方 ARB 索引。

### Q2：国行 `17.0.1.200` 运行 `x9u-gbl-chainload-app` 报 `Kernel mismatch` 怎么办？
**请改用 `v0.4.2`。** `v0.3.4` 仅支持 `17.0.0.106` 内核（`ab15865446`）；CN `17.0.1.200` 内核（`ab16372235`）需使用 `v0.4.2` 的 Shizuku + `Shark-en` 后端。

### Q3：`PMA110_17.0.0.106` 转欧版 `CPH2841_17.0.1.200` 会触发 ARB 防回滚吗？
**本机实测双方 MBN v7 ARB 均为 `0`，不会触发回滚也不会拉高熔丝。**

### Q4：为何不能直接 Fastboot 刷欧版包？第 5 步和第 7 步为何关键？
国行物理 `super` 分区（`19,671,285,760` B）小于欧版（`20,451,426,304` B），必须先用 CN2EU 扩容。第 5 步「Flash ABL?」务必选 **`Vol- (NO)`** 保留 `abl`；第 7 步必须先 **Reboot Recovery** 刷新 GPT 再 **Format Data**。

### Q5：转欧版后如何升级 Full OTA 并保 Root 与 GBL？
关闭自动更新，仅用欧版 Full OTA；100% 提示重启时**先别重启**，依次在 SukiSU/KSU「安装到未启用槽位」并补回 `16.0.6 abl` 到未启用槽位后再重启。（`x9u-ota-keep-abl v1.0` 已通过主机与 `mksh`/`Toybox` 沙盒测试，尚未在实机经历真实 Full OTA 验证。）

### Q6：转欧版后可以干净回锁吗？
据 XDA `4812001` #17 社区实测可行（**作者本机未实测**）。回锁前必须刷回同版欧版官方 `init_boot`、`recovery_a/b`、`abl_a/b` 并 `fastboot erase efisp`，缺一步必卡开机。

---

## 5. 参考项目与致谢

- `koaaN/x9u-gbl-chainload-app`：https://github.com/koaaN/x9u-gbl-chainload-app
- `1vivy/gbl-chainload`：https://github.com/1vivy/gbl-chainload
- `Dere3046/arb_inspector`：https://github.com/Dere3046/arb_inspector
- `RikkaApps/Shizuku`：https://github.com/RikkaApps/Shizuku
- `SukiSU-Ultra/SukiSU-Ultra`：https://github.com/SukiSU-Ultra/SukiSU-Ultra
- XDA OPPO Find X9 Ultra 板块：https://xdaforums.com/f/oppo-find-x9-ultra.13022/

---

## 6. 仓库结构与 KSU 模块下载 / 打包

> **验证状态标注：`Experimental / Sandbox-Verified`**
> `x9u-ota-keep-abl` 模块已通过 10 组主机测试与 Android `mksh` + `Toybox` 沙盒对抗测试，但**尚未在目标机经历一次真实欧版 Full OTA 实机写入验证**。

- **直接下载（推荐）**：前往 [GitHub Releases (`v1.0`)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) 下载 `x9u-ota-keep-abl-v1.0.zip` 并核对 `SHA256SUMS.txt`（`3d79c8b25d16cd2c1c7d28e420f345e61e5d0f0de8968346ba917b94bf1efde7`）。
- **自行打包**：获取已验证的 `16.0.6 abl.img`（`278328` bytes，SHA-256 `4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d`）后运行：

```bash
python scripts/build-module.py /path/to/abl.img
```
