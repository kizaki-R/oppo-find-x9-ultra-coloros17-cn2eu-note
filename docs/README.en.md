**Language**: [繁體中文（台灣）](../README.md) | [简体中文](README.zh-CN.md) | **English** | [日本語](README.ja.md) | [Español](README.es.md)

# OPPO Find X9 Ultra (PMA110 to CPH2841) ColorOS 17.0.1.200 Unlock, CN2EU Guide, ARB Check & Keep Root OTA Notes

Field-tested notes for unlocking the bootloader on Chinese **OPPO Find X9 Ultra (`PMA110`, ColorOS `17.0.0.106` / `17.0.1.200`)** via `x9u-gbl-chainload-app`, converting CN to EU (**`CPH2841_17.0.1.200`**) with OrangeFox R12 without bricking, verifying **Qualcomm MBN v7 anti-rollback (`ARB=0`)**, rooting with **SukiSU Nova**, and keeping Root + GBL across **Full OTA** updates.

[![Release](https://img.shields.io/github/v/release/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note?label=Release)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) ![Target](https://img.shields.io/badge/Target-PMA110%20%E2%86%92%20CPH2841-blue) ![ColorOS](https://img.shields.io/badge/ColorOS-17.0.0.106%20%E2%86%92%2017.0.1.200-brightgreen) ![KSU Module](https://img.shields.io/badge/KSU%20Module-Experimental%20%2F%20Sandbox--Verified-orange) [![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](../LICENSE)

> **Disclaimer**: This document records only facts, verification checks, and risks observed on a single hardware unit and audited open-source repositories. It does not guarantee compatibility with other models, project IDs, kernel builds, or future firmware updates. Low-level partition flashing carries hard-brick and permanent data-loss risks; back up everything and verify before flashing.

---

## 1. Verified Hardware Scope & Boundaries

### 1.1 Tested Device State (Before / After)

| Item | Initial State (CN) | Post-Conversion State (EU) |
|---|---|---|
| Model / Device | `PMA110` / `OP61BDL1` | `CPH2841` (`CPH2841EEA`) / `OP627CL1` |
| Project ID (`ro.boot.prjname`) | `25021` | `25021` (hardware unchanged) |
| Firmware | `PMA110_17.0.0.106(CN01)` | `CPH2841_17.0.1.200(EX01)` |
| OTA Build | `PMA110_11.C.20_1200_202610051630` | `CPH2841_11.C.12_1120_202611051006` |
| Security Patch | `2026-09-01` | `2026-11-01` |
| Kernel | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` |
| Active Slot | `_b` | `_a` (switched by CN2EU installer) |
| Physical `super` Partition | `19,671,285,760` bytes (`0x494800000`) | `20,451,426,304` bytes (resized by installer) |
| MBN v7 ARB Index (`xbl_config`/`xbl`/`abl`) | `0` (ARB 0) | `0` (ARB 0) |
| Bootloader State | `locked` / `green` → `unlocked` / `orange` | `unlocked` / `orange` (`16.0.6 ABL` + `gbl-chainload 2.3.4` retained) |
| Root | SukiSU Nova `v3.0.0` (LKM on `init_boot_b`) | SukiSU Nova `v3.0.0` (LKM on `init_boot_a`) |

### 1.2 Verification Levels

- **Hardware-verified on device**:
  - `x9u-gbl-chainload-app v0.3.4` (Shizuku + `CVE-2026-98260`) temporary root and dual-slot `abl` + `efisp` installation.
  - Persistent unlock via `gbl-chainload 2.3.4` (`fastboot flashing unlock`, verified across reboot as `unlocked: yes` and `ro.boot.flash.locked=0`).
  - Dual-slot `OrangeFox-R12.0-Unofficial-lighthouse.img` (`v1.1`) flash and `adb sideload` of `Recovery Flasher F9U CN2EU 17.0.1.200.zip` (keeping vulnerable `abl`, expanding `super`, rebooting back to recovery, formatting data, booting `CPH2841_17.0.1.200`).
  - EU `init_boot_a` LKM patching and flashing.
- **Source / Sandbox / Unit-tested only (not yet run during a live Full OTA on target device)**:
  - `X9U OTA Keep ABL (GBL Guard) v1.0` KSU module: passed 10 host tests and Android `mksh` + `Toybox` adversarial sandbox tests; not yet live-tested against an actual EU Full OTA.
- **Researched only (not applied on device)**:
  - Rebuilding `gbl-chainload mode-2` `efisp` for `17.0.1.200` / PIF + Tricky Store setup.
  - Clean bootloader relock after CN2EU conversion.

### 1.3 `x9u-gbl-chainload-app` Supported Kernel Matrix (Including CN `17.0.1.200`)

Per upstream `koaaN/x9u-gbl-chainload-app` `README.md` (`v0.4.2`, 2026-12-05) and XDA `4812001` #17 (supported Project IDs: `25021`, `25022`, `25211`):

| ColorOS Release | Exact Required Kernel (`uname -r`) | Temp-Root Backend | Min App Version | Verification Source |
|---|---|---|---|---|
| ColorOS 16 (`PRE 16.0.10.600`) | `6.12.58-android16-6-g7704a1ae279b-ab15213644-4k` | Legacy `preload` (no Shizuku) | `v0.2.1+` | Upstream docs / XDA |
| ColorOS 17 (`17.0.0.106`) | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | Shizuku + `CVE-2026-98260` | `v0.3.4+` | **Verified on this unit** |
| ColorOS 17 (`17.0.1.200`) | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` | Shizuku + `Shark-en` (restricted broker) | **`v0.4.2`** | Upstream docs / XDA `4812001` #17 |

> Devices already on CN `17.0.1.200` must use `v0.4.2` (`v0.3.4` rejects its kernel with `Kernel mismatch`).

---

## 2. Critical Risks & Real-World Pitfalls Discovered

### 2.1 Brick / Loss-of-Fastboot Risks

1. **Flashing ColorOS 16 CN2EU on a ColorOS 17 unit → Hard Brick / Step 7 Black Screen**: ColorOS 17 units must convert to a matching **ColorOS 17** package (`CN2EU 17.0.1.200`), never `16.0.9.403`. Always check ARB indices before flashing.
2. **CN2EU Step 5 "Flash ABL?" Trap → Losing GBL / Fastboot**: OrangeFox sideload UI may not auto-scroll; pressing `Vol+` twice at Step 4 accidentally selects `YES` at Step 5 and overwrites `abl`. Pause 1–2s after Step 4 `Vol+`, then press **`Vol- (NO)`** and verify `Keeping the current ABL`.
3. **Skipping Step 7 (Reboot Recovery) after GPT Resize**: You must reboot back into Recovery to reload the resized `super`/`userdata` GPT before running **Format Data** and booting Android.
4. **Relocking Without Full Stock Restoration**: Running `fastboot flashing lock` while OrangeFox, patched `init_boot`, or `efisp` GBL remains installed will prevent booting.

### 2.2 Practical Gotchas

- **Physical `super` Partition Mismatch**: CN `19,671,285,760` B vs. EU `20,451,426,304` B. Never flash standard fastboot regional packages on an unconverted CN unit.
- **GBL `v2.3.4` `fastboot flashing unlock` UI**: Skips the confirmation prompt (`WARNING: data wipe skipped`) and may still display a cached `"locked"` state until you verify `fastboot oem device-info` (`Device unlocked: true`) and run `fastboot reboot bootloader`.
- **ColorOS 17 Shizuku Setup**: Must disable "Permission monitoring" (or enable "Disable System Optimisation") in Developer Options. If ColorOS renders the keyboard behind the pairing notification, start `libshizuku.so` via USB ADB or inject the pairing code with `adb shell input text`.
- **OrangeFox R12**: Uncheck `Reflash OrangeFox after flashing a ROM` before sideloading; never flash CN2EU from `/sdcard` (use `adb sideload` or USB OTG).
- **KSU / SukiSU Safe Mode**: Accidentally pressing Volume Down during boot hides the module install button; a normal reboot exits Safe Mode.

---

## 3. Pre-Flash "Zero-Guess" Verification Checklist

1. **Read-Only Device Identity Check**: Confirm `ro.boot.prjname`, exact `uname -r`, `ro.boot.slot_suffix`, and lock state via ADB.
2. **Release Hash & Source Audit**: Verify `SHA256SUMS` and inspect manifest/scripts before running third-party flashers.
3. **Full Read-Only Partition Backup**: Dump `xbl_a/b`, `xbl_config_a/b`, `abl_a/b`, `efisp`, `recovery_a/b`, `persist`, `modemst1/2`, `fsg`, `fsc`, `oplusreserve1` with `SHA256SUMS.txt`.
4. **Qualcomm MBN v7 ARB Comparison**: Parse ELF Hash Segments (`((p_flags >> 24) & 7) == 2`) of `xbl_config`/`xbl`/`abl`; verify Metadata v2/v3 `+8` (`anti_rollback_version`) and `+136` (`oem_id == 0x51`), and confirm `target ARB >= device ARB`.
5. **CN2EU ZIP & `super.img` Integrity Check**: Audit `update-binary`, verify `OTA_FILES_HERE/super.img` is `STORED` (`compress_type == 0`), Sparse magic `0xed26ff3a`, and expanded size equals `20,451,426,304` bytes.
6. **`init_boot.img` & Fastboot Triple-Check**: Verify `8 MiB`, `ANDROID!` Header v4, `kernel_size == 0`, patched ramdisk `kernelsu.ko` + matching `vermagic`, and confirm `unlocked == yes`, `current-slot`, and `partition-size:init_boot_<slot> == 0x800000` before flashing.

---

## 4. Post-Conversion Paths & Future OTA Guidelines

### 4.1 Path A: Keep Unlocked + Root (Used on This Unit)
- Confirm active slot (`_a` after CN2EU), patch stock EU `17.0.1.200` `init_boot.img`, flash `init_boot_a`, and keep stock `init_boot.img` on PC.
- Play Integrity (researched, not yet applied): rebuild `gbl-chainload mode-2` `efisp` for `17.0.1.200`, or use software stack (SukiSU Umount + Zygisk + `PlayIntegrityFork` + `Tricky Store`).

### 4.2 Path B: Clean Relock (Community-Reported in XDA `4812001` #17, Not Tested by Author)
> **Warning**: Relocking without completing every step below will fail to boot (bootloop); updating to an unsupported kernel after relocking may permanently remove unlock capability.
1. Restore matching stock EU `init_boot`, `recovery_a/b`, and `abl_a/b`.
2. Run `fastboot erase efisp`.
3. Run `fastboot flashing lock`, confirm on device, and Format Data in stock Recovery.

### 4.3 Full OTA Sequence (Keeping Root + GBL)
1. Complete EU Full OTA installation (**do NOT tap Restart**).
2. In SukiSU / KSU: **Install → Install to Inactive Slot**.
3. In Modules tab: run **X9U OTA Keep ABL** Action and confirm `ABL_VERIFY_OK` + `EFISP_PE_HEADER_OK`.
4. Reboot into the new slot (if it fails to boot, Android A/B automatically falls back to the previous slot, or boot GBL and run `fastboot set_active <old_slot> && fastboot reboot`).

### 4.4 Future Update Checklist
- Disable "Automatic system updates" in Developer Options; use **Full OTA** packages only (never incremental OTAs).
- Never let an OTA overwrite `abl` without retaining Root (otherwise you lose both GBL and the ability to re-flash vulnerable `abl`).
- Before major Android/ColorOS upgrades (e.g., ColorOS 18), wait for community ARB and `xbl ↔ abl` compatibility reports.
- Rebuild `mode-2` `efisp` whenever `vbmeta` changes.

### 4.5 Hardening Highlights in `action.sh`
Audited and sandbox-tested against: Android `mksh` 32-bit signed integer overflow (`0x80000000` / `0xffffffff` wraparound), `blockdev --getro` + `blockdev --flushbufs` + `drop_caches` uncached readback, full 1 MiB zero-padded 4K-aligned writes, fail-closed MBN v7/v8 `ARB=0` gate, atomic lockfile & symlink/TOCTOU protection, and `head -c` + `conv=fsync` backup safety.

---

## FAQ

### Q1: Can a CN ColorOS 17 (`PMA110`) unit flash the older ColorOS 16 CN2EU package?
**No — it causes a hard brick or Step 7 black screen.** ColorOS 17 units must use a matching ColorOS 17 conversion package (such as `CN2EU 17.0.1.200`) after verifying ARB indices.

### Q2: Why does `x9u-gbl-chainload-app` show `Kernel mismatch` on CN `17.0.1.200`?
**Use `v0.4.2`.** `v0.3.4` only supports `17.0.0.106` (`ab15865446`); CN `17.0.1.200` (`6.12.69-android16-6-g5fd39602326e-ab16372235-4k`) requires `v0.4.2` (Shizuku + `Shark-en` backend).

### Q3: Does converting `PMA110_17.0.0.106` to EU `CPH2841_17.0.1.200` trigger Qualcomm ARB?
**Both builds measured `ARB=0` (MBN v7, OEM ID `0x51`) on `xbl_config`, `xbl`, and `abl`** — it will not trigger anti-rollback or blow any ARB fuses.

### Q4: Why can't I flash EU fastboot packages directly, and why are Step 5 and Step 7 critical?
CN physical `super` (`19,671,285,760` B) is smaller than EU (`20,451,426,304` B) and must be resized by CN2EU first. At Step 5 ("Flash ABL?"), select **`Vol- (NO)`** to keep GBL/Fastboot; at Step 7, **Reboot Recovery** first to reload the new GPT before **Format Data**.

### Q5: How do I install an EU Full OTA update while keeping Root and GBL?
Disable automatic system updates and flash **EU Full OTA only**. When it prompts Restart, **do NOT reboot yet**: run SukiSU/KSU **Install to Inactive Slot**, then restore verified `16.0.6 abl` onto the inactive slot before rebooting. (`x9u-ota-keep-abl v1.0` is host/sandbox-verified, not yet live-tested during an actual EU Full OTA.)

### Q6: Can I cleanly relock the bootloader after CN2EU conversion?
Community-reported as working in XDA `4812001` #17 (**not tested by author**). You must first restore matching stock EU `init_boot`, `recovery_a/b`, and `abl_a/b`, plus run `fastboot erase efisp`, before `fastboot flashing lock`.

---

## 5. Credits & References

- `koaaN/x9u-gbl-chainload-app`: https://github.com/koaaN/x9u-gbl-chainload-app
- `1vivy/gbl-chainload`: https://github.com/1vivy/gbl-chainload
- `Dere3046/arb_inspector`: https://github.com/Dere3046/arb_inspector
- `RikkaApps/Shizuku`: https://github.com/RikkaApps/Shizuku
- `SukiSU-Ultra/SukiSU-Ultra`: https://github.com/SukiSU-Ultra/SukiSU-Ultra
- XDA OPPO Find X9 Ultra Forum: https://xdaforums.com/f/oppo-find-x9-ultra.13022/

---

## 6. Module Download & Self-Build

> **Status: `Experimental / Sandbox-Verified`**
> `x9u-ota-keep-abl` passed 10 host tests and Android `mksh` + `Toybox` adversarial sandbox tests, but **has not yet been run during a live EU Full OTA on target hardware**.

- **Direct Download**: Get `x9u-ota-keep-abl-v1.0.zip` and verify `SHA256SUMS.txt` (`3d79c8b25d16cd2c1c7d28e420f345e61e5d0f0de8968346ba917b94bf1efde7`) from [GitHub Releases (`v1.0`)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest).
- **Build from Source**: Obtain verified `16.0.6 abl.img` (`278328` bytes, SHA-256 `4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d`) and run:

```bash
python scripts/build-module.py /path/to/abl.img
```
