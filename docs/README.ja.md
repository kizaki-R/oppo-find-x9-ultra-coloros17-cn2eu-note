**Language / 言語切替**: [繁體中文（台灣）](../README.md) | [简体中文](README.zh-CN.md) | [English](README.en.md) | **日本語** | [Español](README.es.md)

# OPPO Find X9 Ultra（PMA110 → CPH2841）ColorOS 17 ブートローダー解除・CN2EU 17.0.1.200 欧州版変換・ARB 検証・OTA Root 維持ノート

中国版 **OPPO Find X9 Ultra（`PMA110` / ColorOS 17）** のブートローダーアンロック、OrangeFox R12 を用いた欧州版 **`CPH2841_17.0.1.200`**（CN2EU）への変換、**Qualcomm MBN v7 ARB（アンチロールバック）検査**、**SukiSU Nova** による Root 化、および **Full OTA** 後に Root と GBL を維持するための検証記録と文鎮化（ハードブリック）回避手順です。

[![Release](https://img.shields.io/github/v/release/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note?label=Release)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) ![Target](https://img.shields.io/badge/Target-PMA110%20%E2%86%92%20CPH2841-blue) ![ColorOS](https://img.shields.io/badge/ColorOS-17.0.0.106%20%E2%86%92%2017.0.1.200-brightgreen) ![KSU Module](https://img.shields.io/badge/KSU%20Module-Experimental%20%2F%20Sandbox--Verified-orange) [![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](../LICENSE)

> **免責事項**: 本ドキュメントは単一の実機および公開ソースコード上で検証した事実・検査手順・リスクのみを記録したものです。他機種・他 Project ID・他カーネルや今後の公式アップデートでの動作は保証しません。低レベルパーティションの書き換えは文鎮化（ハードブリック）やデータ完全消去のリスクを伴うため、必ずバックアップと事前検証を行った上で自己責任で実施してください。

---

## 1. 実機検証環境と検証済み範囲

### 1.1 実機状態（変換前 / 変換後）

| 項目 | 初期状態（中国版 CN） | 変換後状態（欧州版 EU） |
|---|---|---|
| モデル / デバイス | `PMA110` / `OP61BDL1` | `CPH2841`（`CPH2841EEA`）/ `OP627CL1` |
| Project ID (`ro.boot.prjname`) | `25021` | `25021`（ハードウェア不変） |
| ファームウェア | `PMA110_17.0.0.106(CN01)` | `CPH2841_17.0.1.200(EX01)` |
| OTA Build | `PMA110_11.C.20_1200_202610051630` | `CPH2841_11.C.12_1120_202611051006` |
| セキュリティパッチ | `2026-09-01` | `2026-11-01` |
| カーネル | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` |
| アクティブスロット | `_b` | `_a`（CN2EU スクリプトにより切替） |
| 物理 `super` パーティション | `19,671,285,760` bytes（`0x494800000`） | `20,451,426,304` bytes（スクリプトで拡張） |
| MBN v7 ARB インデックス (`xbl_config`/`xbl`/`abl`) | `0`（ARB 0） | `0`（ARB 0） |
| Bootloader 状態 | `locked` / `green` → `unlocked` / `orange` | `unlocked` / `orange`（`16.0.6 ABL` + `gbl-chainload 2.3.4` 維持） |
| Root | SukiSU Nova `v3.0.0` (LKM on `init_boot_b`) | SukiSU Nova `v3.0.0` (LKM on `init_boot_a`) |

### 1.2 検証ステータス区分

- **実機で検証済み**：
  - `x9u-gbl-chainload-app v0.3.4`（Shizuku + `CVE-2026-98260`）による一時 root 取得および `abl_a/b`・`efisp` 書き込み。
  - `gbl-chainload 2.3.4` での `fastboot flashing unlock` と再起動後の永続アンロック確認（`unlocked: yes`、`ro.boot.flash.locked=0`）。
  - `OrangeFox-R12.0-Unofficial-lighthouse.img` (`v1.1`) 両スロット焼き込み、`adb sideload` による `Recovery Flasher F9U CN2EU 17.0.1.200.zip` 導入（`abl` 保持、`super` 拡張、Recovery 再起動→Format Data→`CPH2841_17.0.1.200` 起動）。
  - EU 版 `init_boot_a` の LKM パッチおよび焼き込み。
- **ソース・サンドボックス検証のみ（実機での Full OTA 未実施）**：
  - 自作 KSU モジュール `X9U OTA Keep ABL (GBL Guard) v1.0`：ホスト 10 テストおよび Android `mksh` + `Toybox` サンドボックス環境での異常系・境界値テスト合格。
- **調査のみ（実機未適用）**：
  - `17.0.1.200` 向け `gbl-chainload mode-2` `efisp` 再構築、PIF / Tricky Store 構成、クリーンリロック手順。

### 1.3 `x9u-gbl-chainload-app` 対応カーネル一覧（CN `17.0.1.200` 対応含む）

上流 `koaaN/x9u-gbl-chainload-app` 最新 `README.md`（`v0.4.2`, 2026-12-05）および XDA `4812001` #17 に基づく一覧（対応 Project ID：`25021` / `25022` / `25211`）：

| ColorOS バージョン | 完全一致が必要な Kernel (`uname -r`) | 一時 Root バックエンド | 最低 App 版 | 検証元 |
|---|---|---|---|---|
| ColorOS 16 (`PRE 16.0.10.600`) | `6.12.58-android16-6-g7704a1ae279b-ab15213644-4k` | 旧 `preload`（Shizuku 不要） | `v0.2.1+` | 上流文書 / XDA |
| ColorOS 17 (`17.0.0.106`) | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | Shizuku + `CVE-2026-98260` | `v0.3.4+` | **実機にて検証済み** |
| ColorOS 17 (`17.0.1.200`) | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` | Shizuku + `Shark-en` | **`v0.4.2`** | 上流文書 / XDA `4812001` #17 |

> すでに CN `17.0.1.200` の端末は必ず `v0.4.2` を使用してください（`v0.3.4` では `Kernel mismatch` になります）。

---

## 2. 発見した重大リスクと注意点

1. **ColorOS 17 端末への ColorOS 16 変換パッケージ焼き込み → 文鎮化（ハードブリック）/ Step 7 ブラックアウト**：ColorOS 17 からは必ず ColorOS 17 用変換パッケージ（`CN2EU 17.0.1.200`）を使用し、事前に双方の ARB を確認すること。
2. **CN2EU Step 5「Flash ABL?」での誤操作 → GBL / Fastboot 喪失**：Sideload 画面が自動スクロールしない場合があるため、Step 4 で `Vol+` を 1 回押した後に 1–2 秒待ち、Step 5 は必ず **`Vol- (NO)`**（`Keeping the current ABL`）を選択すること。
3. **GPT 拡張後の Step 7（Reboot Recovery）スキップ厳禁**：`super` 拡張後は必ず Recovery へ再起動して GPT を再読み込みしてから **Format Data** を行うこと。
4. **完全純正化前の `fastboot flashing lock` 厳禁**：OrangeFox・Root 済み `init_boot`・`efisp` GBL が残ったままリロックすると起動不能になります。
5. **その他の実務ポイント**：GBL `v2.3.4` のアンロック時は確認画面が出ず `WARNING: data wipe skipped` となるため、`fastboot oem device-info` と `fastboot reboot bootloader` で `unlocked: yes` を確認；OrangeFox では `Reflash OrangeFox after flashing a ROM` のチェックを外し、内部ストレージ（`/sdcard`）からは絶対に焼かないこと。

---

## 3. 焼き込み前の事前検査チェックリスト

1. `adb shell uname -a` と `getprop` で Project ID・カーネル・スロット・ロック状態を確認。
2. 公式 Release の `SHA256SUMS` とソースコード権限を事前確認。
3. `xbl_a/b`・`xbl_config_a/b`・`abl_a/b`・`efisp`・`recovery_a/b`・`persist`・`modemst1/2`・`fsg`・`fsc`・`oplusreserve1` を読み取り専用で完全バックアップ。
4. Qualcomm ELF Hash Segment（MBN v7 Metadata v2/v3：`+8` が `anti_rollback_version`、`+136` が `oem_id == 0x51`）を解析し、`対象パッケージ ARB >= 実機 ARB` を確認。
5. 変換 ZIP 内の `update-binary` を確認し、`super.img` が `STORED`（無圧縮）・Sparse Magic `0xed26ff3a`・展開サイズ `20,451,426,304` bytes であることを検証。
6. `init_boot.img` が `8 MiB`・`ANDROID!` Header v4・`kernel_size == 0` であること、Fastboot で `unlocked == yes`・`current-slot`・`partition-size:init_boot_<slot> == 0x800000` を確認してから焼き込むこと。

---

## 4. EU 変換後の運用ルートと今後の OTA 注意点

- **ルート A（アンロック＋Root 維持・検証端末で採用）**：アクティブスロット（変換後は `_a`）の純正 EU `init_boot.img` をパッチして `init_boot_a` へ焼き込み、純正 `init_boot.img` を PC に保管。Play Integrity は `mode-2` `efisp` 再構築またはソフトウェア構成（Umount + Zygisk + `PlayIntegrityFork` + `Tricky Store`）を検討。
- **ルート B（クリーンリロック・XDA `4812001` #17 報告／作者未検証）**：同バージョンの純正 EU `init_boot`・`recovery_a/b`・`abl_a/b` を復元 → `fastboot erase efisp` → `fastboot flashing lock` → 純正 Recovery で Format Data（データ初期化）。（手順漏れは起動不可、再アンロック不能リスクあり）
- **Full OTA 時の標準手順（Root + GBL 維持）**：開発者オプションの自動システム更新をオフにし、欧州版 **Full OTA のみ（差分 OTA は使用不可）**を使用。100% 完了後（**再起動前**）に ① SukiSU/KSU で「非アクティブスロットへインストール」→ ② `X9U OTA Keep ABL` モジュールの Action を実行し `ABL_VERIFY_OK` + `EFISP_PE_HEADER_OK` を確認 → ③ 再起動。万一新スロットが起動しない場合は A/B 自動フォールバックまたは GBL で `fastboot set_active <旧スロット> && fastboot reboot`。
- **メジャーアップデート（将来の ColorOS 18 等）**：ARB 上昇や `xbl ↔ abl` 仕様変更の可能性があるため、必ずコミュニティ報告を確認してから実施すること。

---

## よくある質問（FAQ）

### Q1：中国版 ColorOS 17（`PMA110`）に旧 ColorOS 16 の CN2EU パッケージを焼けますか？
**不可（文鎮化／Step 7 ブラックアウトの原因）。** ColorOS 17 からは必ず対応する ColorOS 17 変換パッケージ（`CN2EU 17.0.1.200`）を使用し、事前に ARB を確認してください。

### Q2：CN `17.0.1.200` で `x9u-gbl-chainload-app` が `Kernel mismatch` になる場合は？
**`v0.4.2` を使用してください。** `v0.3.4` は `17.0.0.106`（`ab15865446`）専用で、`17.0.1.200`（`ab16372235`）には `v0.4.2`（Shizuku + `Shark-en`）が必要です。

### Q3：`PMA110_17.0.0.106` から欧州版 `CPH2841_17.0.1.200` への変換で ARB は発動しますか？
**実機での検証では双方とも MBN v7 `ARB=0`（OEM ID `0x51`）であり、ロールバック保護は発動せずヒューズ（eFuse）も焼かれません。**

### Q4：通常の Fastboot 欧州版 ROM を直接焼けない理由と Step 5 / Step 7 の重要性は？
中国版の物理 `super`（`19,671,285,760` B）は欧州版（`20,451,426,304` B）より小さいため CN2EU での拡張が必須です。Step 5（「Flash ABL?」）は必ず **`Vol- (NO)`** を選び、Step 7 では必ず **Reboot Recovery** で GPT を再読み込みしてから **Format Data** を実行してください。

### Q5：欧州版変換後に Full OTA で Root と GBL を維持するには？
自動システム更新をオフにし、欧州版 **Full OTA のみ**を使用します。完了後**再起動せず**に SukiSU/KSU の「非アクティブスロットへインストール」と `16.0.6 abl` の非アクティブスロット復元を行ってから再起動してください。（`x9u-ota-keep-abl v1.0` はサンドボックス検証済み、実機 Full OTA 未検証。）

### Q6：欧州版変換後にクリーンリロック（`fastboot flashing lock`）できますか？
XDA `4812001` #17 で成功報告があります（**作者実機では未検証**）。必ず同バージョンの純正欧州版 `init_boot`・`recovery_a/b`・`abl_a/b` を復元し `fastboot erase efisp` を実行してからリロックしてください。

---

## 5. 参考プロジェクト・謝辞

- `koaaN/x9u-gbl-chainload-app`: https://github.com/koaaN/x9u-gbl-chainload-app
- `1vivy/gbl-chainload`: https://github.com/1vivy/gbl-chainload
- `Dere3046/arb_inspector`: https://github.com/Dere3046/arb_inspector
- `RikkaApps/Shizuku`: https://github.com/RikkaApps/Shizuku
- `SukiSU-Ultra/SukiSU-Ultra`: https://github.com/SukiSU-Ultra/SukiSU-Ultra
- XDA OPPO Find X9 Ultra フォーラム: https://xdaforums.com/f/oppo-find-x9-ultra.13022/

---

## 6. モジュールダウンロードとビルド

> **検証状態: `Experimental / Sandbox-Verified`**
> `x9u-ota-keep-abl` はホスト 10 テストおよび Android `mksh` + `Toybox` サンドボックス環境での異常系・境界値テスト（32-bit 整数オーバーフロー・ARB=1 遮断・排他ロック競合等）を通過していますが、**実機での実際の EU Full OTA 書き込み検証は未実施です**。

- **直接ダウンロード**: [GitHub Releases (`v1.0`)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) から `x9u-ota-keep-abl-v1.0.zip` を取得し、`SHA256SUMS.txt`（`3d79c8b25d16cd2c1c7d28e420f345e61e5d0f0de8968346ba917b94bf1efde7`）を照合してください。
- **ソースからビルド**: 検証済み `16.0.6 abl.img`（`278328` bytes, SHA-256 `4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d`）を用意し以下を実行：

```bash
python scripts/build-module.py /path/to/abl.img
```
