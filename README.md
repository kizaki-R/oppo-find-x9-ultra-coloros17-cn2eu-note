**Language / 語言切換**：**繁體中文（台灣）** | [简体中文](docs/README.zh-CN.md) | [English](docs/README.en.md) | [日本語](docs/README.ja.md) | [Español](docs/README.es.md)

# OPPO Find X9 Ultra（PMA110 → CPH2841）ColorOS 17 解鎖 Bootloader、CN2EU 17.0.1.200 轉歐版、ARB 防回滾與 Root 實戰筆記

記錄國行 **OPPO Find X9 Ultra（`PMA110_17.0.0.106`）** 透過 `x9u-gbl-chainload-app` 與 `gbl-chainload 2.3.4` 解鎖 Bootloader、使用 OrangeFox R12 轉區歐版 **`CPH2841_17.0.1.200`**、進行 **Qualcomm MBN v7 ARB 防回滾檢驗**，以及刷入 **SukiSU Nova Root** 並在 **Full OTA** 更新後保留 Root 與 GBL 的實測步驟與防磚避坑清單。

[![Release](https://img.shields.io/github/v/release/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note?label=Release)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) ![Target](https://img.shields.io/badge/Target-PMA110%20%E2%86%92%20CPH2841-blue) ![ColorOS](https://img.shields.io/badge/ColorOS-17.0.0.106%20%E2%86%92%2017.0.1.200-brightgreen) ![KSU Module](https://img.shields.io/badge/KSU%20Module-Experimental%20%2F%20Sandbox--Verified-orange) [![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

**目錄**：[1. 實測環境與支援對照](#1-實測環境與已驗證邊界) · [2. 高危風險與踩坑總覽](#2-探索過程中發現的高危風險與踩坑總覽) · [3. 刷機前檢驗清單](#3-刷機前必做的零猜測檢驗清單) · [4. 轉歐版後路線與 OTA 注意事項](#4-轉歐版後路線選擇保持-root-vs-乾淨回鎖與未來-ota-注意事項) · [5. 常見問題 FAQ](#5-常見問題-faq) · [6. 參考專案與致謝](#6-參考專案與致謝) · [7. 模組下載與打包](#7-本專案結構與-ksu-模組下載--打包)

> **聲明**：本文件僅記錄實際於單台硬體與公開原始碼上驗證過的事實、檢驗方法與踩坑風險，不保證適用於其他機型、Project ID、核心版本或未來官方更新。底層分區操作具硬磚與資料永久清除風險，請在完成完整備份與前置驗證後自行評估操作。

---

## 1. 實測環境與已驗證邊界

### 1.1 實機硬體與韌體起點 / 終點

| 項目 | 初始狀態（國行 CN） | 轉換後狀態（歐版 EU） |
|---|---|---|
| 機型 / 代號 | `PMA110` / `OP61BDL1` | `CPH2841`（`CPH2841EEA`）/ `OP627CL1` |
| Project ID (`ro.boot.prjname`) | `25021` | `25021`（硬體不變） |
| 系統版本 | `PMA110_17.0.0.106(CN01)` | `CPH2841_17.0.1.200(EX01)` |
| OTA Build | `PMA110_11.C.20_1200_202610051630` | `CPH2841_11.C.12_1120_202611051006` |
| 安全修補程式 | `2026-09-01` | `2026-11-01` |
| 核心版本 | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` |
| 活動槽位 | `_b` | `_a`（由 CN2EU 腳本切換） |
| 實體 `super` 分區 | `19,671,285,760` bytes（`0x494800000`） | `20,451,426,304` bytes（由腳本擴展） |
| MBN v7 ARB 索引 (`xbl_config`/`xbl`/`abl`) | `0`（ARB 0） | `0`（ARB 0） |
| Bootloader 狀態 | `locked` / `green` → 解鎖後 `unlocked` / `orange` | `unlocked` / `orange`（保留 `16.0.6 ABL` + `gbl-chainload 2.3.4`） |
| Root 方案 | SukiSU Nova `v3.0.0` (LKM on `init_boot_b`) | SukiSU Nova `v3.0.0` (LKM on `init_boot_a`) |

### 1.2 驗證狀態分級（誠實標註）

- **已於實機完整驗證**：
  - `x9u-gbl-chainload-app v0.3.4`（Shizuku + `CVE-2026-98260`）取得暫時 root 並寫入雙槽 `abl` 與 `efisp`
  - `gbl-chainload 2.3.4` 執行 `fastboot flashing unlock` 並重啟驗證持久解鎖（`unlocked: yes`、`ro.boot.flash.locked=0`）
  - 雙槽刷入 `OrangeFox-R12.0-Unofficial-lighthouse.img` (`v1.1`)
  - ADB Sideload 刷入 `Recovery Flasher F9U CN2EU 17.0.1.200.zip`（保留 `abl`、擴展 `super`、重進 Recovery 格式化、成功開進 `CPH2841_17.0.1.200`）
  - 歐版 `init_boot_a` LKM 修補與刷寫
- **僅完成原始碼 / 沙盒 / 單元測試（尚未在目標機實機點按執行）**：
  - 自製 OTA ABL 保護 KSU 模組（`X9U OTA Keep ABL / GBL Guard v1.0`）：已通過 10 組主機正負向測試與 Android `mksh` + `Toybox` 沙盒對抗測試，尚未實際經過一次真實歐版 Full OTA 實機驗證。
- **僅完成資料調查（未實機套用）**：
  - `gbl-chainload mode-2` 針對 `17.0.1.200` 重建 `efisp` 假回鎖與 PIF / Tricky Store 模組配置。
  - 轉歐版後乾淨回鎖（`fastboot flashing lock`）。

### 1.3 `x9u-gbl-chainload-app` 解鎖核心支援對照（含 CN `17.0.1.200`）

依據上游 `koaaN/x9u-gbl-chainload-app` 最新 `README.md`（`v0.4.2`，2026-12-05）與 XDA `4812001` #17 社群實測，三組支援白名單如下（Project ID 硬門檻均為 `25021` / `25022` / `25211`）：

| 系統版本 | 必須精準匹配的 Kernel (`uname -r`) | 暫時 Root 後端 | 最低 App 版本 | 驗證來源 |
|---|---|---|---|---|
| ColorOS 16 (`PRE 16.0.10.600`) | `6.12.58-android16-6-g7704a1ae279b-ab15213644-4k` | 原 `preload`（免 Shizuku） | `v0.2.1+` | 上游文件 / XDA |
| ColorOS 17 (`17.0.0.106`) | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | Shizuku + `CVE-2026-98260` | `v0.3.4+` | **本機實測通過** |
| ColorOS 17 (`17.0.1.200`) | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` | Shizuku + `Shark-en`（受限 broker 移交） | **`v0.4.2`** | 上游文件 / XDA `4812001` #17 |

> 注意：若裝置核心字串不在上表內，App 會直接拒絕執行；已升至 CN `17.0.1.200` 的裝置請務必下載 `v0.4.2`（舊版 `v0.3.4` 會報 `Kernel mismatch`）。

---

## 2. 探索過程中發現的高危風險與踩坑總覽

### 2.1 致命風險（處理不當會硬磚或失去 Fastboot）

1. **ColorOS 17 直接刷 ColorOS 16 轉區包 → 硬磚 / 第 7 步黑屏**
   - 早期 CN2EU 教學（`16.0.9.403`）僅適用於 ColorOS 16。XDA 討論串（`4799566` #401–#457）已有多起 ColorOS 17 使用者強刷 ColorOS 16 轉區包，在第 7 步重進 Recovery 時黑屏且無法啟動 `fastbootd`，最後只能透過付費／返廠 EDL 救磚。
   - **原則**：ColorOS 17 來源機只能使用對應的 **ColorOS 17 轉區包**（例如 `CN2EU 17.0.1.200`）；且刷機前務必實測比對雙方 `xbl_config` / `xbl` / `abl` 的 **ARB（Anti-Rollback）索引**。
2. **CN2EU 第 5 步「Flash ABL?」誤選 YES → 失去 GBL / 無法進 Fastboot**
   - OrangeFox 的 ADB Sideload 畫面有時不會自動捲動，容易在第 4 步按完 `Vol+` 後誤以為沒反應又按一次，直接把第 5 步選成 `Vol+ (YES)` 覆蓋掉脆弱版 `abl`（XDA `4808065`、`4799566` #454–#456 已有災情）。
   - **防呆**：第 4 步按一次 `Vol+` 後停頓 1–2 秒觀察輸出，第 5 步務必按 **`Vol- (NO)`** 確認出現 `Keeping the current ABL`。
3. **跳過第 7 步（Reboot Recovery）直接進系統或格式化**
   - CN2EU 腳本剛剛修改了 GPT（將 `super` 從 `19.67 GB` 擴展為 `20.45 GB` 並移動 `userdata` 起始扇區）。必須先 **Reboot Recovery** 讓核心重新載入新 GPT，再執行 **Format Data**，最後才開進 Android。
4. **未完整還原原廠即執行 `fastboot flashing lock`**
   - 只要仍保留 OrangeFox、Root 修補過的 `init_boot` 或 `efisp` 中的 GBL 卻直接回鎖，必然無法通過驗證開機。
   - 乾淨回鎖前必須先刷回對應目前版本的原廠 `init_boot`、`recovery_a/b`、`abl_a/b`，並執行 `fastboot erase efisp`。

### 2.2 常見實戰陷阱與工具行為差異

- **CN 與 EU 實體 `super` 分區大小不同**：國行 `19,671,285,760` B vs. 歐版 `20,451,426,304` B。絕不可在未擴展 `super` 的國行機上直接刷一般 Fastboot 區域包（`4798969` 亦明確警告 `DO NOT FLASH ON CN DEVICE`）。
- **GBL `v2.3.4` 執行 `fastboot flashing unlock` 不跳確認視窗**：客製 FastbootLib 會直接更新 `devinfo` 並輸出 `WARNING: data wipe skipped`，螢幕當下仍可能顯示舊的 `DEVICE STATE - locked` 且 `getvar unlocked` 顯示快取值 `no`。需改查 `fastboot oem device-info`（確認 `Device unlocked: true`）並執行 `fastboot reboot bootloader` 重進驗證 `unlocked: yes`。
- **ColorOS 17 啟動 Shizuku 的兩道障礙**：
  - 系統鍵盤在通知欄無線配對輸入框後方被遮擋（可直接用有線 ADB 啟動 `libshizuku.so` 或以 `adb shell input text` 代輸入配對碼）。
  - 若未在開發者選項關閉「權限監控」或開啟「停用系統最佳化」，Shizuku 會報 `The permission of adb is limited`。
- **OrangeFox R12 注意事項**：
  - 開啟 ADB Sideload 前，建議取消勾選 `Reflash OrangeFox after flashing a ROM`，避免刷完 GPT 剛變動時額外觸發重刷干擾。
  - 嚴禁將轉區 ZIP 放在手機內部儲存空間（`/sdcard`）安裝，因腳本必須卸載 `/data` 才能調整 GPT；只能用 `adb sideload` 或 USB OTG。
- **KSU / SukiSU 安全模式誤觸**：開機過程誤觸音量下鍵會進入「安全模式」，模組分頁的安裝按鈕會被隱藏，正常重開機一次即可解除。
- **歐版轉區後的 OTA 與 ABL 覆蓋**：不可點增量更新（Incremental OTA）；刷歐版完整更新包（Full OTA，俗稱全量包）時，新槽位的 `abl` 會被官方新版覆蓋，導致重開切換後失去 GBL 入口（不會變磚也不會重新上鎖，但需在重開前透過 Root 補回脆弱版 `abl` 到未啟用槽位）。

---

## 3. 刷機前必做的「零猜測」檢驗清單

以下所有檢驗皆為**純唯讀檢查**，建議在動任何分區前逐一確認。

### 3.1 實機版本、Project ID、核心與鎖定狀態檢查

```bash
adb shell uname -a
adb shell 'for k in ro.product.model ro.product.device ro.boot.prjname ro.build.display.id ro.build.version.ota ro.build.version.security_patch ro.boot.slot_suffix ro.boot.vbmeta.device_state ro.boot.flash.locked ro.boot.verifiedbootstate; do echo "$k=$(getprop $k)"; done'
```

確認重點：
- `ro.boot.prjname` 必須在工具白名單內（如 `25021` / `25022` / `25211`）。
- `uname -r` 必須與暫時 root 工具支援的核心字串**一字不差**（例如 `6.12.69-android16-6-g242e1a07f878-ab15865446-4k`）。
- 記住當前 `ro.boot.slot_suffix`（`_a` 或 `_b`），後續刷 `init_boot` 時不可刷錯槽位。

### 3.2 開源工具與 APK 完整性核對

1. 確認下載的官方 Release APK 與 `SHA256SUMS` 一致。
2. 審閱原始碼權限（例如檢查 `AndroidManifest.xml` 是否無多餘網路權限、確認刷寫腳本具備寫入後讀回比對機制）。

### 3.3 原機關鍵分區唯讀備份（轉區前必做）

取得 Root 後，建議先唯讀備份下列分區至電腦並產生 `SHA256SUMS.txt`：
- 啟動與防回滾：`xbl_a/b`、`xbl_config_a/b`、`abl_a/b`、`efisp`
- Recovery：`recovery_a/b`
- 校準與基頻：`persist`、`modemst1`、`modemst2`、`fsg`、`fsc`、`oplusreserve1`

> 注意：手機 `/data/local/tmp` 暫存檔若以 `uid=0` 建立且權限 `700`，`adb pull`（UID 2000）會遇到 `Permission denied`；需設適當權限與 context 並在拉回後立刻刪除手機端暫存檔。

### 3.4 Qualcomm MBN v7 Anti-Rollback（ARB）實測比對

不要只看版本號大小（例如 `.200 > .106`）猜測是否會觸發回滾。可直接解析原機與目標包內 `xbl_config.img`、`xbl.img`、`abl.img` 的 Qualcomm ELF Hash Segment（`((p_flags >> 24) & 7) == 2`）：

- MBN v7 結構（參考 `Dere3046/arb_inspector` `MetadataV20` / `MetadataV30`）：
  - Hash Segment 標頭 40 bytes：`+4` 為 `mbn_version` (`7`)、`+8` 為 `common_meta_sz` (`0x18`)、`+12` 為 `qti_meta_sz`、`+16` 為 `oem_meta_sz` (`0xe0`)。
  - `qti_metadata` 位於 `seg_off + 40 + common_meta_sz`；`oem_metadata` 位於 `qti_off + qti_meta_sz`。
  - 在 Metadata v2/v3 中：**`+0` 為 `major_version`、`+8` 為 `anti_rollback_version` (u32 LE)、`+136` 為 `oem_id` (OPPO 為 `0x51`)**。
- 安全條件：`目標包 ARB >= 本機目前 ARB`（本次實測 CN `.106` 與 EU `.200` 雙方均為 `ARB = 0`，既不會觸發回滾，也不會拉高硬體熔絲）。

### 3.5 轉區 ZIP 結構與 `super.img` 預檢

開刷 `Recovery Flasher F9U CN2EU 17.0.1.200.zip` 前，先以 Python 檢查：
1. **審閱 `META-INF/com/google/android/update-binary`**：確認 Project ID 白名單、`sgdisk --pretend` 乾跑驗證、目標 `super` 大小（`20,451,426,304` B）、以及是否保留 `recovery` 與 `persist`/`modemst`。
2. **確認 `OTA_FILES_HERE/super.img` 在 ZIP 內為 `STORED`（`compress_type == 0`）**：`stored_zip_streamer` 依賴無壓縮串流，若自行重壓縮成 DEFLATE 會刷寫失敗。
3. **驗證 `super.img` Sparse 標頭**：Magic 必須為 `0xed26ff3a`，`blk_sz * total_blks` 展開大小必須精準等於目標 `super` 容量（`4096 * 4993024 = 20,451,426,304` bytes）。
4. **驗證 `OTA_FILES_HERE/init_boot.img` AVB 資訊**：確認 OS 版本與安全修補程式日期（`2026-11-01`）符合預期。

### 3.6 `init_boot.img` 修補與刷寫前檢驗

1. **檢驗原廠 `init_boot.img`**：
   - 檔案大小為 `8,388,608` bytes（8 MiB）、Magic `ANDROID!`、Header v4、`kernel_size == 0`（確保沒有拿成 `boot.img`）、AVB 安全修補程式日期與實機一致。
2. **檢驗修補後 `init_boot.img`**：
   - 大小維持 `8,388,608` bytes、`ramdisk_size` 合理增加、LZ4 ramdisk 內可檢出 `kernelsu.ko` 與對應 `android16-6.12` 的 `vermagic`（例如 `6.12.76-4k aarch64`）。
   - 切換不同 KSU 分支（例如 KernelSU Next → SukiSU Nova）時，**務必拿原廠乾淨 `init_boot` 重新修補**，絕不二次修補。
3. **Fastboot 刷寫前三重核對**：
   - 核對 `fastboot getvar unlocked` == `yes`
   - 核對 `fastboot getvar current-slot`（例如 `a` → 刷 `init_boot_a`，切勿刷錯槽或誤刷 `boot`）
   - 核對 `fastboot getvar partition-size:init_boot_<slot>` == `0x800000`

---

## 4. 轉歐版後路線選擇（保持 Root vs. 乾淨回鎖）與未來 OTA 注意事項

### 4.1 路線 A：保持解鎖 + Root（作者本機採用路線）

適合需要 Root、模組或彈性控管系統的使用者：
1. **刷入 Root（LKM 模式，不動原廠 `boot` 核心）**：
   - 轉完歐版後活動槽位已由腳本切換至 **`_a`**（刷前務必以 `getprop ro.boot.slot_suffix` 與 `fastboot getvar current-slot` 二次確認）。
   - 取歐版 `17.0.1.200` 原廠 `init_boot.img` 以 SukiSU Nova `v3.0.0` 或 KernelSU Next `v3.4.2` 修補後，刷入 **`init_boot_a`**（絕不誤刷 `boot`）。
   - 務必於電腦留存對應版本之原廠 `init_boot.img` 作為模組異常時的救命還原檔。
2. **Play Integrity / 隱藏方向（資料整理，尚未於本機實測）**：
   - **硬體層假回鎖（`1vivy/gbl-chainload` `mode-2`）**：因先前 `efisp` 內建的 `mode-2` profile 對應的是歐版 `17.0.0.101` 的 `vbmeta`，轉成 `17.0.1.200` 後 `vbmeta` 已不同，需針對 `17.0.1.200` 重建並更新 `efisp`，優點是無須依賴外部 `keybox.xml`。
   - **軟體層方案**：SukiSU / KSU 開啟全域「預設卸載模組（Umount）」+ Zygisk（NyaZygisk / ReZygisk / ZygiskNext）+ `PlayIntegrityFork` + `Tricky Store`（搭配有效 `keybox.xml` 與對齊 `security_patch.txt`）。

### 4.2 路線 B：乾淨回鎖（XDA 社群實測整理，作者本機未實測）

適合希望恢復原生 **Widevine L1、Strong Play Integrity、Google Wallet 與官方自動 OTA** 的使用者（參考 XDA `4812001` #17 實測回報）：

> **高危警告**：只要手機仍留有 OrangeFox、修補過的 `init_boot` 或 `efisp` 內的 GBL 就直接執行上鎖，**必卡開機**；此外，回鎖後若透過官方 OTA 升級到尚未收錄漏洞的新核心，未來可能**無法再次解鎖**。

必要前置與執行順序（所有原廠映像必須取自**與目前系統完全相同版本**的歐版全量包，例如 `CPH2841_17.0.1.200`）：
1. 若已刷 Root，先刷回原廠 `init_boot`（`fastboot flash init_boot_a init_boot.img` / `init_boot_b`）。
2. 刷回雙槽原廠 Recovery：`fastboot flash recovery_a recovery.img` 與 `fastboot flash recovery_b recovery.img`。
3. 刷回雙槽原廠 ABL：`fastboot flash abl_a abl.img` 與 `fastboot flash abl_b abl.img`。
4. 清除 GBL Chainload：`fastboot erase efisp`。
5. 執行上鎖：`fastboot flashing lock`，依螢幕指示確認，並於原廠 Recovery 完成 **Format Data** 後重開機。

### 4.3 保留 Root + GBL 的完整更新包（Full OTA）標準順序

假設目前活動槽位為 `_a`，正在安裝歐版完整更新包（Full OTA）到未啟用槽位 `_b`：

1. 完成歐版完整更新包安裝（進度 100%，系統跳出「立即重新啟動」）。**此時切勿點重開機**。
2. 開啟 SukiSU Nova / KSU → **安裝 → 安裝到未啟用槽位（Install to Inactive Slot）**（只修補 `init_boot_b`）。
3. 執行保留 ABL 動作（只處理 `abl_b`，不動活動槽 `_a` 也不動 `init_boot_b`）。
4. 確認兩步皆驗證成功後再重開機切換至 `_b`。
5. **退路**：整個過程完全不更動健康舊槽 `_a`。若新槽 `_b` 無法開機，Android A/B 重試失敗會自動回退 `_a`，或於開機震動瞬間按住 `Vol+` 進入 GBL 執行 `fastboot set_active a && fastboot reboot`。

### 4.4 未來系統更新注意事項 Checklist

- **關閉系統自動更新**：在開發者選項停用「自動系統更新」，避免背景自動下載安裝並重開機。
- **只用歐版完整更新包（Full OTA），絕不點增量更新（Incremental OTA）**：解鎖與 Root 狀態下增量包會因分區雜湊不符失敗；日後皆應使用歐版完整更新包升級（`super` 已於轉區時擴展完成，之後不需再跑 CN2EU）。
- **切勿在未留 Root 的狀態下讓 OTA 覆蓋 `abl`**：若完整更新包把新槽 `abl` 蓋成官方新版且你也沒保留 Root，會同時失去 GBL 與補寫 `abl` 的權限；只要留著 SukiSU/KSU Root，即使忘記先補 `abl` 也仍有退路。
- **跨大版本更新（如未來 ColorOS 18 / Android 18）先觀望**：大版本可能拉高 `xbl`/`abl` ARB 或更動 `xbl ↔ abl` 內部協定，務必先看社群實測並核對新包 ARB，切勿盲目沿用舊 `16.0.6 abl`。
- **若有啟用 `mode-2` 假回鎖**：每次系統更新只要 `vbmeta` 變動，都需同步重建對應版本的 `mode-2` `efisp`。

### 4.5 編寫底層分區保護腳本（KSU `action.sh`）時的實戰防呆檢驗

在設計與紅隊稽核自製 OTA ABL 保護模組時，實際抓出並驗證了以下 6 類容易被忽略的底層陷阱：

1. **Android `/system/bin/sh` (`mksh`) 為 32-bit 有號整數**：
   - 實測 `$((0x80000000))` 會溢位成 `-2147483648`、`$((0xffffffff))` 為 `-1`。
   - 任何涉及分區大小（`blockdev --getsize64`）或二進位偏移／長度的比較，都必須先過濾純數字與位數上限、拒絕 bit 31 置位數值，且 ARB 建議直接比對原始 4-byte 十六進位是否為 `00000000`，避免整數回繞繞過檢查。
2. **Page Cache 讀回假陽性**：
   - 寫入區塊裝置後直接 `dd` 讀回比對，可能讀到 Linux 記憶體 Page Cache 而掩蓋底層寫保護（LSM / `ro` flag）。
   - 寫前必須檢查 `blockdev --getro == 0`；寫後必須先 `sync`、`blockdev --flushbufs` 與（可用時）`drop_caches`，再讀回完整分區比對 SHA-256。
3. **分區尾端殘留位元組**：
   - `abl` 分區為 1 MiB（`1,048,576` B），而 `abl 16.0.6` 僅 `278,328` B；實測原機備份尾端 `770,248` B 全為 `0x00`。寫入前應先在暫存區補零成 4K 對齊的完整分區大小再寫入，避免殘留 OTA 新版 ABL 尾端資料。
4. **Fail-Closed ARB 閘門**：
   - 覆寫未啟用槽位 `abl` 前，必須先解析該槽位的 `xbl_config`、`xbl`、`abl`；只要偵測到任一 `ARB != 0`、非 OPPO OEM ID（`0x51`）或未知 MBN 格式，立即中止拒絕寫入。
5. **並發重入鎖與 `/data/local/tmp` Symlink/TOCTOU 防護**：
   - 使用 `umask 077`、不帶 `-p` 的 `mkdir -m 0700` 建立鎖目錄與暫存工作目錄，拒絕預先存在或為符號連結的路徑，防止快速連點兩下 Action 同時寫入分區。
6. **大區塊 `dd` Short-Read 與備份強制寫入磁碟（fsync）**：
   - 擷取非 4K 倍數前段（`278,328` B）時改用 `head -c` 並核對實際位元組數；覆寫前備份檔以 `dd bs=4096 conv=fsync` 強制寫入磁碟並驗證 SHA-256。

> **唯一殘餘硬體邊界**：若未來跨大版本（如 ColorOS 18）官方在維持 `ARB=0` 的前提下大改了 `xbl ↔ abl` 私有協定，靜態檢查無法提前預知；因此跨大版本前仍應先觀望社群實測，並仰賴「絕不更動健康舊槽」作為最後退路。

---

## 5. 常見問題 FAQ

### Q1：國行 ColorOS 17（`PMA110`）可以直接刷早期的 ColorOS 16 CN2EU 轉區包嗎？
**不行，會造成硬磚或第 7 步黑屏。** 早期 `16.0.9.403` 轉區教學僅適用於 ColorOS 16；XDA 已有案例顯示 ColorOS 17 強刷 ColorOS 16 轉區包會在第 7 步重進 Recovery 時黑屏且無法啟動 `fastbootd`。ColorOS 17 必須使用對應的 ColorOS 17 轉區包（如 `CN2EU 17.0.1.200`），且刷前須確認雙方 ARB 索引。

### Q2：國行 `17.0.1.200` 執行 `x9u-gbl-chainload-app` 出現 `Kernel mismatch` 怎麼辦？
**請改用 `x9u-gbl-chainload-app v0.4.2`。** 舊版 `v0.3.4` 僅支援 `17.0.0.106` 核心（`ab15865446`）；依上游文件與 XDA `4812001` #17 實測，CN `17.0.1.200` 核心（`6.12.69-android16-6-g5fd39602326e-ab16372235-4k`）須使用 `v0.4.2` 的 Shizuku + `Shark-en` 後端，且裝置 Project ID 必須為 `25021` / `25022` / `25211`。

### Q3：從 `PMA110_17.0.0.106` 轉成歐版 `CPH2841_17.0.1.200` 會觸發 Qualcomm ARB 防回滾嗎？
**本機實測雙方 MBN v7 ARB 均為 `0`，不會觸發防回滾也不會拉高熔絲。** 實測比對原機與歐版 `17.0.1.200` 的 `xbl_config`、`xbl` 與 `abl` ELF Hash Segment（OEM ID `0x51`），其 `anti_rollback_version` 均為 `0`。操作其他版本前仍建議實際解析確認 `目標包 ARB >= 本機 ARB`。

### Q4：為什麼不能直接對國行 `PMA110` 用 Fastboot 刷歐版包？CN2EU 第 5 步與第 7 步為何關鍵？
因為國行實體 `super` 分區為 `19,671,285,760` bytes，小於歐版的 `20,451,426,304` bytes，須先由 CN2EU 腳本擴展 `super`。刷寫時第 5 步「Flash ABL?」務必選 **`Vol- (NO)`** 保留脆弱版 `abl`（誤選 YES 會失去 GBL 與 Fastboot）；第 7 步必須先 **Reboot Recovery** 重載新 GPT，再執行 **Format Data**。

### Q5：轉為歐版 `CPH2841` 後，如何升級官方 Full OTA 並保留 Root 與 GBL？
請關閉「自動系統更新」並**只刷歐版 Full OTA**（勿用增量 OTA）。Full OTA 跑完 100% 提示重啟時**切勿直接重開機**，應先在 SukiSU / KSU 執行「安裝到未啟用槽位」，再將脆弱版 `16.0.6 abl` 補回未啟用槽位後才重啟。（註：本倉庫 `x9u-ota-keep-abl v1.0` 模組已完成主機與 `mksh` + `Toybox` 沙盒對抗測試，但尚未在實機經過真實歐版 Full OTA 實機驗證。）

### Q6：轉成歐版後可以執行 `fastboot flashing lock` 乾淨回鎖嗎？
據 XDA `4812001` #17 社群實測可行，但**作者本機未實測**。回鎖前必須先刷回**同版本歐版原廠** `init_boot`、`recovery_a/b`、`abl_a/b` 並執行 `fastboot erase efisp`，遺漏任一步必卡開機；且回鎖後若升級至未收錄漏洞的新核心，未來可能無法再次解鎖。

---

## 6. 參考專案與致謝

- `koaaN/x9u-gbl-chainload-app`：https://github.com/koaaN/x9u-gbl-chainload-app
- `1vivy/gbl-chainload`：https://github.com/1vivy/gbl-chainload
- `Dere3046/arb_inspector`（MBN v7 Metadata 結構參考）：https://github.com/Dere3046/arb_inspector
- `RikkaApps/Shizuku`：https://github.com/RikkaApps/Shizuku
- `SukiSU-Ultra/SukiSU-Ultra`（SukiSU Nova）：https://github.com/SukiSU-Ultra/SukiSU-Ultra
- XDA OPPO Find X9 Ultra 討論專區：https://xdaforums.com/f/oppo-find-x9-ultra.13022/
  - Bootloader 解鎖討論串：https://xdaforums.com/t/app-guide-oppo-find-x9-ultra-bootloader-unlock.4798835/
  - CN 轉 Global 主討論串：https://xdaforums.com/t/rom-pma110-pma120-convert-cn-to-global.4799566/
  - ColorOS 17 轉 EU `17.0.1.200` 實測討論串：https://xdaforums.com/t/oppo-find-x9-ultra-pma110-cn-coloros-17-to-eu-17-0-1-200-has-anyone-successfully-converted.4812001/

---

## 7. 本專案結構與 KSU 模組下載 / 打包

> **驗證狀態標註：`Experimental / Sandbox-Verified`**
> 本專案附帶的 `x9u-ota-keep-abl` 模組已完成 10 組主機正負向測試與 Android `mksh` + `Toybox` 沙盒對抗測試（含 MBN v7 ARB=1 攔截、`0x80000000` 32-bit 溢位攔截、`0xffffffff` 大小回繞攔截與並發鎖競爭測試），但**尚未實際於目標機走過一次真實歐版 Full OTA 實機寫入測試**。使用前請先審閱 `action.sh` 原始碼並自行評估風險。

本專案**不包含**任何裝置分區備份或 OPPO 專有二進位映像（如 `abl.img`），僅收錄實戰驗證筆記、純文字 KSU 防護模組原始碼與校驗打包腳本（預打包模組請至 Releases 下載）：

```text
.
├── README.md                              # 繁體中文（台灣）主文件
├── docs/
│   ├── README.zh-CN.md                    # 简体中文版
│   ├── README.en.md                       # English
│   ├── README.ja.md                       # 日本語
│   └── README.es.md                       # Español
├── ksu-modules/
│   └── x9u-ota-keep-abl/
│       ├── module.prop                    # 模組資訊
│       ├── customize.sh                   # 安裝階段 Project ID 與 payload SHA-256 檢查
│       └── action.sh                      # 加固版 OTA ABL 保護腳本（含 MBN v7/v8 ARB=0 閘門）
└── scripts/
    └── build-module.py                    # 校驗 16.0.6 abl.img SHA-256 後打包可安裝 ZIP
```

### 下載預打包模組或自行打包

- **直接下載（推薦）**：前往 [GitHub Releases (`v1.0`)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) 下載 `x9u-ota-keep-abl-v1.0.zip` 並核對 `SHA256SUMS.txt`（`3d79c8b25d16cd2c1c7d28e420f345e61e5d0f0de8968346ba917b94bf1efde7`）。
- **自行從原始碼打包**：從上游開源專案 `koaaN/x9u-gbl-chainload-app` 取得已驗證之 `16.0.6 abl.img`（大小 `278328` bytes、SHA-256 `4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d`）後執行：

```bash
python scripts/build-module.py /path/to/abl.img
```

腳本會核對檔案大小與 SHA-256、強制腳本使用 Unix LF 與執行權限，並輸出至 `dist/x9u-ota-keep-abl-v1.0.zip`。
