#!/system/bin/sh
# Hardened Action script for OPPO Find X9 Ultra (25021 / 25022 / 25211):
# Restores verified 16.0.6 ABL onto the INACTIVE slot after a Full OTA (BEFORE rebooting).
# Protections:
#   1. Exact Project ID & root (uid 0) gate + atomic concurrency lockfile
#   2. umask 077 + symlink-safe private workdir (ignores untrusted TMPDIR_WORK in production)
#   3. Android mksh 32-bit signed integer overflow & bounds checks on all binary/size fields
#   4. Active vs. inactive slot audit + bootctl next-slot check + active-slot ABL audit
#   5. Fail-closed Qualcomm ELF + MBN v7/v8 ARB=0 gate on inactive xbl_config / xbl / abl
#   6. Block device read-only check + fsynced full OTA ABL backup
#   7. Zero-padded full-partition 4K-aligned write + cache-flushed readback verification
#   8. Read-only EFISP PE/COFF ('MZ') header check

set -u
umask 077
export PATH="$PATH:/data/adb/ksu/bin:/data/adb/ap/bin:/system/bin:/vendor/bin"

MODDIR="${0%/*}"
ABL_SRC="$MODDIR/payload/abl.img"
EXPECTED_ABL_SHA256="4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d"
EXPECTED_ABL_SIZE=278328
EXPECTED_OPPO_OEM_ID=81  # 0x51
LOCK_DIR="/data/local/tmp/x9u_keep_abl.lock"
HAVE_LOCK=0

if [ "${X9U_SOURCE_ONLY:-0}" = "1" ]; then
  TMPDIR_WORK="${TMPDIR_WORK:-/data/local/tmp/x9u_keep_abl.$$}"
else
  TMPDIR_WORK="/data/local/tmp/x9u_keep_abl.$$"
fi

cleanup() {
  case "$TMPDIR_WORK" in
    /data/local/tmp/x9u_keep_abl.*)
      if [ -d "$TMPDIR_WORK" ] && [ ! -L "$TMPDIR_WORK" ]; then
        rm -rf "$TMPDIR_WORK" 2>/dev/null || true
      fi
      ;;
  esac
  if [ "$HAVE_LOCK" -eq 1 ]; then
    rm -rf "$LOCK_DIR" 2>/dev/null || true
  fi
}

fail() {
  echo ""
  echo "[ERROR] $*"
  echo "[SAFE] Operation aborted. Do NOT reboot until you review the message above."
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command missing: $1"
}

is_safe_uint() {
  # Reject empty, non-digits, leading sign, or >8 digits (>=100,000,000) to prevent 32-bit mksh overflow
  _v="$1"
  case "$_v" in
    ""|*[!0-9]*) return 1 ;;
  esac
  [ "${#_v}" -le 8 ]
}

acquire_lock() {
  if [ -L "$LOCK_DIR" ]; then
    fail "Refusing to run: $LOCK_DIR is a symbolic link."
  fi
  if mkdir -m 0700 "$LOCK_DIR" 2>/dev/null; then
    HAVE_LOCK=1
    printf '%s\n' "$$" > "$LOCK_DIR/pid" 2>/dev/null || true
    return 0
  fi
  # Check if existing lock belongs to a dead process
  if [ -f "$LOCK_DIR/pid" ] && [ ! -L "$LOCK_DIR/pid" ]; then
    _old_pid="$(tr -d ' \t\r\n' < "$LOCK_DIR/pid" 2>/dev/null || true)"
    case "$_old_pid" in
      ""|*[!0-9]*) ;;
      *)
        if ! kill -0 "$_old_pid" 2>/dev/null; then
          rm -rf "$LOCK_DIR" 2>/dev/null || true
          if mkdir -m 0700 "$LOCK_DIR" 2>/dev/null; then
            HAVE_LOCK=1
            printf '%s\n' "$$" > "$LOCK_DIR/pid" 2>/dev/null || true
            return 0
          fi
        fi
        ;;
    esac
  fi
  fail "Another instance of X9U OTA Keep ABL is already running (lock: $LOCK_DIR)."
}

get_prj_id() {
  for KEY in ro.boot.prjname ro.boot.project_name ro.boot.prjid ro.boot.project_id ro.product.prjname; do
    VAL="$(/system/bin/getprop "$KEY" 2>/dev/null | tr -d '\r\n')"
    if [ -n "$VAL" ]; then
      printf '%s' "$VAL"
      return 0
    fi
  done
  return 1
}

# Read unsigned integer (1, 2, or 4 bytes LE) safely on 32-bit signed mksh.
# For 4-byte reads, rejects values >= 0x80000000 (bit 31 set) so callers never receive negative wraparounds.
read_le_nonneg() {
  _file="$1"
  _off="$2"
  _len="$3"
  _hex="$(od -An -tx1 -j "$_off" -N "$_len" "$_file" 2>/dev/null | tr -d ' \t\r\n')"
  [ "${#_hex}" -eq $((_len * 2)) ] || return 1
  if [ "$_len" -eq 1 ]; then
    printf '%d' "$((0x${_hex}))"
  elif [ "$_len" -eq 2 ]; then
    _b0="${_hex%??}"
    _b1="${_hex#??}"
    printf '%d' "$((0x${_b1}${_b0}))"
  elif [ "$_len" -eq 4 ]; then
    _b0="$(printf '%s' "$_hex" | cut -c1-2)"
    _b1="$(printf '%s' "$_hex" | cut -c3-4)"
    _b2="$(printf '%s' "$_hex" | cut -c5-6)"
    _b3="$(printf '%s' "$_hex" | cut -c7-8)"
    # Reject >= 0x80000000 to avoid 32-bit signed integer negative values in mksh
    [ "$((0x${_b3}))" -lt 128 ] || return 1
    printf '%d' "$((0x${_b3}${_b2}${_b1}${_b0}))"
  else
    return 1
  fi
}

# Read exact 4-byte hex string (8 lowercase hex chars) without 32-bit arithmetic conversion.
read_raw_hex4() {
  _hex="$(od -An -tx1 -j "$2" -N 4 "$1" 2>/dev/null | tr -d ' \t\r\n' | tr 'A-F' 'a-f')"
  [ "${#_hex}" -eq 8 ] || return 1
  printf '%s' "$_hex"
}

# Fail-closed Qualcomm ELF (32/64-bit) + MBN v7/v8 ARB inspector.
# Rejects any image with ARB != 0, out-of-bounds offset, 32-bit overflow, unknown MBN version, or parse error.
# Reference: Dere3046/arb_inspector MetadataV20/V30 (oem_metadata +8 = anti_rollback_version, +136 = oem_id).
check_qcom_arb_zero() {
  _src="$1"
  _label="$2"
  _img="$TMPDIR_WORK/arb_${_label}.bin"

  # Bounded read (max 16 MiB = 4096 * 4096) into regular file
  dd if="$_src" of="$_img" bs=4096 count=4096 2>/dev/null || {
    echo "[ARB-FAIL] Cannot read $_label ($_src)"
    return 1
  }
  _fsize="$(wc -c < "$_img" | tr -d ' \t\r\n')"
  is_safe_uint "$_fsize" && [ "$_fsize" -gt 64 ] || {
    echo "[ARB-FAIL] $_label invalid image size (${_fsize:-0})"
    rm -f "$_img"
    return 1
  }

  _magic="$(od -An -tx1 -j 0 -N 5 "$_img" 2>/dev/null | tr -d ' \t\r\n' | tr 'A-F' 'a-f')"
  case "$_magic" in
    7f454c4601) _eclass=32 ;;
    7f454c4602) _eclass=64 ;;
    *)
      echo "[ARB-FAIL] $_label is not a valid Qualcomm ELF image (magic=$_magic)"
      rm -f "$_img"
      return 1
      ;;
  esac

  if [ "$_eclass" -eq 64 ]; then
    _phoff="$(read_le_nonneg "$_img" 32 4)" || { echo "[ARB-FAIL] $_label bad phoff"; rm -f "$_img"; return 1; }
    _phoff_hi="$(read_raw_hex4 "$_img" 36)" || { rm -f "$_img"; return 1; }
    [ "$_phoff_hi" = "00000000" ] || { echo "[ARB-FAIL] $_label phoff > 4GB"; rm -f "$_img"; return 1; }
    _phentsz="$(read_le_nonneg "$_img" 54 2)" || { rm -f "$_img"; return 1; }
    _phnum="$(read_le_nonneg "$_img" 56 2)" || { rm -f "$_img"; return 1; }
    [ "$_phentsz" -ge 56 ] && [ "$_phentsz" -le 256 ] || { echo "[ARB-FAIL] $_label bad phentsz=$_phentsz"; rm -f "$_img"; return 1; }
  else
    _phoff="$(read_le_nonneg "$_img" 28 4)" || { echo "[ARB-FAIL] $_label bad phoff"; rm -f "$_img"; return 1; }
    _phentsz="$(read_le_nonneg "$_img" 42 2)" || { rm -f "$_img"; return 1; }
    _phnum="$(read_le_nonneg "$_img" 44 2)" || { rm -f "$_img"; return 1; }
    [ "$_phentsz" -ge 32 ] && [ "$_phentsz" -le 256 ] || { echo "[ARB-FAIL] $_label bad phentsz=$_phentsz"; rm -f "$_img"; return 1; }
  fi

  [ "$_phnum" -gt 0 ] && [ "$_phnum" -le 64 ] || {
    echo "[ARB-FAIL] $_label implausible phnum=$_phnum"
    rm -f "$_img"
    return 1
  }
  [ $((_phoff + _phnum * _phentsz)) -le "$_fsize" ] || {
    echo "[ARB-FAIL] $_label program header table exceeds file size"
    rm -f "$_img"
    return 1
  }

  _found=0
  _i=0
  while [ "$_i" -lt "$_phnum" ]; do
    _poff=$((_phoff + _i * _phentsz))
    if [ "$_eclass" -eq 64 ]; then
      # p_flags is at +4..+7 (LE), so top byte (bits 24..31) is at +7
      _pflags_top="$(read_le_nonneg "$_img" $((_poff + 7)) 1)" || { rm -f "$_img"; return 1; }
      _seg_off_hi="$(read_raw_hex4 "$_img" $((_poff + 12)))" || { rm -f "$_img"; return 1; }
      _seg_sz_hi="$(read_raw_hex4 "$_img" $((_poff + 36)))" || { rm -f "$_img"; return 1; }
      if [ "$_seg_off_hi" != "00000000" ] || [ "$_seg_sz_hi" != "00000000" ]; then
        _i=$((_i + 1))
        continue
      fi
      _seg_off="$(read_le_nonneg "$_img" $((_poff + 8)) 4)" || { _i=$((_i + 1)); continue; }
      _seg_sz="$(read_le_nonneg "$_img" $((_poff + 32)) 4)" || { _i=$((_i + 1)); continue; }
    else
      # ELF32 p_flags is at +24..+27 (LE), so top byte is at +27
      _pflags_top="$(read_le_nonneg "$_img" $((_poff + 27)) 1)" || { rm -f "$_img"; return 1; }
      _seg_off="$(read_le_nonneg "$_img" $((_poff + 4)) 4)" || { _i=$((_i + 1)); continue; }
      _seg_sz="$(read_le_nonneg "$_img" $((_poff + 16)) 4)" || { _i=$((_i + 1)); continue; }
    fi

    # MI_PBT_HASH_SEGMENT: ((p_flags >> 24) & 7) == 2
    _seg_type=$((_pflags_top & 7))
    if [ "$_seg_type" -eq 2 ] && [ "$_seg_sz" -gt 40 ]; then
      _found=1
      break
    fi
    _i=$((_i + 1))
  done

  [ "$_found" -eq 1 ] || {
    echo "[ARB-FAIL] $_label: Qualcomm MBN Hash Segment not found"
    rm -f "$_img"
    return 1
  }

  # Strict bounds check on segment before reading MBN header
  [ "$_seg_off" -le "$_fsize" ] && [ "$_seg_sz" -le $((_fsize - _seg_off)) ] || {
    echo "[ARB-FAIL] $_label: Hash Segment out of file bounds (off=$_seg_off sz=$_seg_sz fsize=$_fsize)"
    rm -f "$_img"
    return 1
  }

  _mbn_ver="$(read_le_nonneg "$_img" $((_seg_off + 4)) 4)" || { echo "[ARB-FAIL] $_label: bad mbn_ver"; rm -f "$_img"; return 1; }
  _common_sz="$(read_le_nonneg "$_img" $((_seg_off + 8)) 4)" || { echo "[ARB-FAIL] $_label: bad common_sz"; rm -f "$_img"; return 1; }
  _qti_sz="$(read_le_nonneg "$_img" $((_seg_off + 12)) 4)" || { echo "[ARB-FAIL] $_label: bad qti_sz"; rm -f "$_img"; return 1; }
  _oem_sz="$(read_le_nonneg "$_img" $((_seg_off + 16)) 4)" || { echo "[ARB-FAIL] $_label: bad oem_sz"; rm -f "$_img"; return 1; }

  case "$_mbn_ver" in
    7|8) ;;
    *)
      echo "[ARB-FAIL] $_label: Unsupported MBN version $_mbn_ver (expected 7 or 8)"
      rm -f "$_img"
      return 1
      ;;
  esac

  [ "$_common_sz" -le 4096 ] && [ "$_qti_sz" -le 16384 ] && [ "$_oem_sz" -ge 140 ] && [ "$_oem_sz" -le 16384 ] || {
    echo "[ARB-FAIL] $_label: Metadata sizes out of safe bounds (c=$_common_sz q=$_qti_sz o=$_oem_sz)"
    rm -f "$_img"
    return 1
  }
  [ $((40 + _common_sz + _qti_sz + _oem_sz)) -le "$_seg_sz" ] || {
    echo "[ARB-FAIL] $_label: Metadata exceeds Hash Segment size"
    rm -f "$_img"
    return 1
  }

  _qti_off=$((_seg_off + 40 + _common_sz))
  _oem_off=$((_qti_off + _qti_sz))
  _qti_arb_hex="00000000"

  if [ "$_qti_sz" -ge 16 ]; then
    _qti_maj="$(read_le_nonneg "$_img" "$_qti_off" 4)" || { rm -f "$_img"; return 1; }
    if [ "$_qti_maj" -lt 2 ]; then
      echo "[ARB-FAIL] $_label: Unsupported QTI metadata major=$_qti_maj"
      rm -f "$_img"
      return 1
    fi
    # Compare raw 4-byte hex directly so even >=0x80000000 ARB values are caught cleanly without 32-bit overflow
    _qti_arb_hex="$(read_raw_hex4 "$_img" $((_qti_off + 8)))" || { rm -f "$_img"; return 1; }
  fi

  _oem_maj="$(read_le_nonneg "$_img" "$_oem_off" 4)" || { rm -f "$_img"; return 1; }
  if [ "$_oem_maj" -lt 2 ]; then
    echo "[ARB-FAIL] $_label: Unsupported OEM metadata major=$_oem_maj"
    rm -f "$_img"
    return 1
  fi
  _oem_arb_hex="$(read_raw_hex4 "$_img" $((_oem_off + 8)))" || { rm -f "$_img"; return 1; }
  _oem_id="$(read_le_nonneg "$_img" $((_oem_off + 136)) 4)" || { rm -f "$_img"; return 1; }

  rm -f "$_img"

  if [ "$_oem_id" -ne "$EXPECTED_OPPO_OEM_ID" ]; then
    echo "[ARB-FAIL] $_label: Unexpected OEM ID $_oem_id (expected $EXPECTED_OPPO_OEM_ID / 0x51)"
    return 1
  fi

  echo "[ARB] $_label: ELF$_eclass MBNv$_mbn_ver meta_v$_oem_maj oem_id=0x$(printf '%x' "$_oem_id") oem_arb_le=0x$_oem_arb_hex qti_arb_le=0x$_qti_arb_hex"

  if [ "$_oem_arb_hex" != "00000000" ] || [ "$_qti_arb_hex" != "00000000" ]; then
    echo "[ARB-BLOCK] $_label has NON-ZERO Anti-Rollback (oem_arb_le=0x$_oem_arb_hex, qti_arb_le=0x$_qti_arb_hex)!"
    echo "[ARB-BLOCK] Flashing ARB=0 16.0.6 ABL onto this slot can FAIL XBL boot verification!"
    return 2
  fi
  return 0
}

# Allow sourcing this file for isolated unit tests of helper functions without executing main
if [ "${X9U_SOURCE_ONLY:-0}" = "1" ]; then
  return 0
fi

trap cleanup EXIT INT TERM

echo "============================================"
echo " X9U OTA Keep ABL (GBL Guard) v1.0"
echo "============================================"

if [ "$(id -u)" -ne 0 ]; then
  fail "Root (uid 0) is required."
fi

for CMD in dd od sha256sum awk tr wc cut head blockdev mkdir rm sync; do
  require_cmd "$CMD"
done

PRJ="$(get_prj_id)"
case "$PRJ" in
  25021|25022|25211)
    echo "[OK] Project ID: $PRJ"
    ;;
  *)
    fail "Unsupported Project ID: ${PRJ:-unknown}"
    ;;
esac

acquire_lock

# Symlink-safe private working directory (no -p; fails closed if pre-existing or symlinked)
if [ -e "$TMPDIR_WORK" ] || [ -L "$TMPDIR_WORK" ]; then
  fail "Refusing to use pre-existing temp path: $TMPDIR_WORK"
fi
mkdir -m 0700 "$TMPDIR_WORK" || fail "Cannot create private temp dir: $TMPDIR_WORK"

ACTIVE_SLOT="$(/system/bin/getprop ro.boot.slot_suffix 2>/dev/null | tr -d '\r\n')"
case "$ACTIVE_SLOT" in
  _a)
    ACTIVE_LETTER="a"
    INACTIVE_SLOT="_b"
    ACTIVE_ABL_NAME="abl_a"
    TARGET_NAME="abl_b"
    TARGET_XBLCFG_NAME="xbl_config_b"
    TARGET_XBL_NAME="xbl_b"
    ;;
  _b)
    ACTIVE_LETTER="b"
    INACTIVE_SLOT="_a"
    ACTIVE_ABL_NAME="abl_b"
    TARGET_NAME="abl_a"
    TARGET_XBLCFG_NAME="xbl_config_a"
    TARGET_XBL_NAME="xbl_a"
    ;;
  *)
    fail "Unexpected active slot suffix: '${ACTIVE_SLOT:-empty}'"
    ;;
esac

ACTIVE_ABL_DEV="/dev/block/by-name/$ACTIVE_ABL_NAME"
TARGET_DEV="/dev/block/by-name/$TARGET_NAME"
TARGET_XBLCFG_DEV="/dev/block/by-name/$TARGET_XBLCFG_NAME"
TARGET_XBL_DEV="/dev/block/by-name/$TARGET_XBL_NAME"
EFISP_DEV="/dev/block/by-name/efisp"

echo "[INFO] Active slot  : $ACTIVE_SLOT (untouched)"
echo "[INFO] Target slot  : $INACTIVE_SLOT -> $TARGET_NAME"

# Slot switch status check (informational guard against running at the wrong time)
if command -v bootctl >/dev/null 2>&1; then
  CUR_NUM="$(bootctl get-current-slot 2>/dev/null | tr -d '\r\n')"
  NEXT_NUM="$(bootctl get-active-boot-slot 2>/dev/null | tr -d '\r\n')"
  if [ -n "$CUR_NUM" ] && [ -n "$NEXT_NUM" ]; then
    if [ "$CUR_NUM" != "$NEXT_NUM" ]; then
      echo "[OK] OTA slot switch detected: slot $CUR_NUM -> next boot slot $NEXT_NUM"
    else
      echo "[WARN] bootctl reports current slot ($CUR_NUM) == next boot slot ($NEXT_NUM)."
      echo "       If you have NOT finished a Full OTA yet, wait until OTA prompts Restart."
      echo "       If you ALREADY rebooted into the new OTA, your ACTIVE slot may hold stock ABL."
    fi
  fi
fi

# Verify embedded payload (reject symlinks)
[ -f "$ABL_SRC" ] && [ ! -L "$ABL_SRC" ] || fail "Missing or symlinked payload: $ABL_SRC"
SRC_SIZE="$(wc -c < "$ABL_SRC" | tr -d ' \t\r\n')"
[ "$SRC_SIZE" = "$EXPECTED_ABL_SIZE" ] || fail "Payload size mismatch: $SRC_SIZE"
SRC_SHA="$(sha256sum "$ABL_SRC" | awk '{print $1}')"
[ "$SRC_SHA" = "$EXPECTED_ABL_SHA256" ] || fail "Payload SHA-256 mismatch: $SRC_SHA"
echo "[OK] Payload 16.0.6 abl.img verified ($SRC_SIZE B)"

# Active slot ABL sanity check (short-read safe via head -c)
if [ -b "$ACTIVE_ABL_DEV" ]; then
  ACT_PRE="$TMPDIR_WORK/active_abl_prefix.img"
  if head -c "$EXPECTED_ABL_SIZE" "$ACTIVE_ABL_DEV" > "$ACT_PRE" 2>/dev/null; then
    ACT_PRE_SZ="$(wc -c < "$ACT_PRE" | tr -d ' \t\r\n')"
    ACT_SHA="$(sha256sum "$ACT_PRE" | awk '{print $1}')"
    if [ "$ACT_PRE_SZ" = "$EXPECTED_ABL_SIZE" ] && [ "$ACT_SHA" = "$EXPECTED_ABL_SHA256" ]; then
      echo "[OK] Active slot ($ACTIVE_ABL_NAME) has 16.0.6 ABL (safe fallback intact)"
    else
      echo "[WARN] Active slot ($ACTIVE_ABL_NAME) does NOT match 16.0.6 ABL!"
      echo "       If you already rebooted after OTA, this script only touches $TARGET_NAME (inactive)."
    fi
    rm -f "$ACT_PRE"
  fi
fi

# Verify target block device & read-only flag (32-bit overflow-safe)
[ -b "$TARGET_DEV" ] || fail "Target block device not found: $TARGET_DEV"
PART_BYTES="$(blockdev --getsize64 "$TARGET_DEV" 2>/dev/null | tr -d '\r\n')"
is_safe_uint "$PART_BYTES" || \
  fail "Invalid or excessively large target partition size for $TARGET_NAME: '${PART_BYTES:-empty}'"
[ "$PART_BYTES" -ge "$EXPECTED_ABL_SIZE" ] && [ "$PART_BYTES" -le 4194304 ] || \
  fail "Target partition $TARGET_NAME size ($PART_BYTES B) outside [278328, 4194304] safety bounds."
[ $((PART_BYTES % 4096)) -eq 0 ] || \
  fail "Target partition $TARGET_NAME size ($PART_BYTES B) is not 4096-byte aligned."

RO_FLAG="$(blockdev --getro "$TARGET_DEV" 2>/dev/null | tr -d '\r\n')"
[ "$RO_FLAG" = "0" ] || \
  fail "$TARGET_NAME is read-only or unreadable (blockdev --getro = '${RO_FLAG:-empty}'). Cannot write."
echo "[OK] $TARGET_NAME size=$PART_BYTES B, ro=$RO_FLAG"

# Build exact partition-sized zero-padded image (eliminates any trailing OTA ABL bytes)
PADDED_ABL="$TMPDIR_WORK/abl_padded.img"
dd if=/dev/zero of="$PADDED_ABL" bs=4096 count=$((PART_BYTES / 4096)) 2>/dev/null || \
  fail "Failed creating zero-padded buffer"
dd if="$ABL_SRC" of="$PADDED_ABL" bs=4096 conv=notrunc 2>/dev/null || \
  fail "Failed copying payload into zero-padded buffer"
PADDED_SIZE="$(wc -c < "$PADDED_ABL" | tr -d ' \t\r\n')"
[ "$PADDED_SIZE" = "$PART_BYTES" ] || fail "Padded image size mismatch: $PADDED_SIZE vs $PART_BYTES"
PADDED_SHA="$(sha256sum "$PADDED_ABL" | awk '{print $1}')"

# Check if target slot ALREADY matches exact zero-padded 16.0.6 ABL
blockdev --flushbufs "$TARGET_DEV" 2>/dev/null || true
CURR_FULL="$TMPDIR_WORK/current_full.img"
dd if="$TARGET_DEV" of="$CURR_FULL" bs=4096 count=$((PART_BYTES / 4096)) 2>/dev/null || \
  fail "Failed reading $TARGET_DEV"
CURR_FULL_SZ="$(wc -c < "$CURR_FULL" | tr -d ' \t\r\n')"
[ "$CURR_FULL_SZ" = "$PART_BYTES" ] || fail "Short read on $TARGET_DEV ($CURR_FULL_SZ vs $PART_BYTES)"
CURR_FULL_SHA="$(sha256sum "$CURR_FULL" | awk '{print $1}')"

if [ "$CURR_FULL_SHA" = "$PADDED_SHA" ]; then
  echo "[OK] $TARGET_NAME already matches exact zero-padded 16.0.6 ABL."
  echo "[OK] No partition write needed (ALREADY_VULNERABLE_ABL)."
else
  # Fail-closed ARB gate on target inactive slot (xbl_config, xbl, abl) BEFORE touching disk!
  echo "[INFO] Running MBN v7/v8 Anti-Rollback (ARB) safety gate on slot $INACTIVE_SLOT ..."
  [ -b "$TARGET_XBLCFG_DEV" ] || fail "Missing $TARGET_XBLCFG_DEV for ARB verification"
  [ -b "$TARGET_XBL_DEV" ] || fail "Missing $TARGET_XBL_DEV for ARB verification"

  check_qcom_arb_zero "$TARGET_XBLCFG_DEV" "$TARGET_XBLCFG_NAME" || \
    fail "ARB gate blocked write ($TARGET_XBLCFG_NAME failed ARB=0 check)."
  check_qcom_arb_zero "$TARGET_XBL_DEV" "$TARGET_XBL_NAME" || \
    fail "ARB gate blocked write ($TARGET_XBL_NAME failed ARB=0 check)."
  check_qcom_arb_zero "$CURR_FULL" "$TARGET_NAME" || \
    fail "ARB gate blocked write ($TARGET_NAME failed ARB=0 check)."
  echo "[OK] ARB safety gate passed: slot $INACTIVE_SLOT is ARB=0 (compatible with 16.0.6 ABL)"

  # Backup existing inactive slot ABL with fsync before overwriting
  TS="$(date +%Y%m%d_%H%M%S 2>/dev/null || echo backup)"
  if [ -d "/sdcard/Download" ] && [ ! -L "/sdcard/Download" ]; then
    BAK_FILE="/sdcard/Download/x9u_ota_backup_${TARGET_NAME}_${TS}_$$.img"
  else
    BAK_FILE="/data/local/tmp/x9u_ota_backup_${TARGET_NAME}_${TS}_$$.img"
  fi
  [ ! -e "$BAK_FILE" ] && [ ! -L "$BAK_FILE" ] || fail "Backup target already exists: $BAK_FILE"
  echo "[INFO] Backing up original $TARGET_NAME to:"
  echo "       $BAK_FILE"
  dd if="$CURR_FULL" of="$BAK_FILE" bs=4096 conv=fsync 2>/dev/null || \
    fail "Failed saving fsynced backup to $BAK_FILE"
  BAK_SHA="$(sha256sum "$BAK_FILE" | awk '{print $1}')"
  [ "$BAK_SHA" = "$CURR_FULL_SHA" ] || fail "Backup verification mismatch!"
  echo "[OK] Backup verified ($PART_BYTES B)"

  # Write full zero-padded 4K-aligned image to inactive slot
  echo "[INFO] Writing zero-padded 16.0.6 ABL ($PART_BYTES B) -> $TARGET_NAME ..."
  dd if="$PADDED_ABL" of="$TARGET_DEV" bs=4096 conv=fsync 2>/dev/null || \
    fail "dd write failed on $TARGET_DEV"
  sync

  # Flush block device buffers and drop page caches to defeat false-positive cached reads
  blockdev --flushbufs "$TARGET_DEV" 2>/dev/null || true
  if [ -w /proc/sys/vm/drop_caches ]; then
    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true
  fi

  # Uncached full-partition read-back verification
  VERIFY_FULL="$TMPDIR_WORK/verify_full.img"
  dd if="$TARGET_DEV" of="$VERIFY_FULL" bs=4096 count=$((PART_BYTES / 4096)) 2>/dev/null || \
    fail "Read-back failed on $TARGET_DEV"
  VERIFY_FULL_SZ="$(wc -c < "$VERIFY_FULL" | tr -d ' \t\r\n')"
  [ "$VERIFY_FULL_SZ" = "$PART_BYTES" ] || \
    fail "Short read during verification ($VERIFY_FULL_SZ vs $PART_BYTES)"
  VERIFY_FULL_SHA="$(sha256sum "$VERIFY_FULL" | awk '{print $1}')"
  [ "$VERIFY_FULL_SHA" = "$PADDED_SHA" ] || \
    fail "Full-partition read-back SHA-256 MISMATCH! ($VERIFY_FULL_SHA != $PADDED_SHA)"

  VERIFY_PRE="$TMPDIR_WORK/verify_prefix.img"
  head -c "$EXPECTED_ABL_SIZE" "$VERIFY_FULL" > "$VERIFY_PRE" 2>/dev/null || \
    fail "Prefix extract failed during verification"
  VERIFY_PRE_SZ="$(wc -c < "$VERIFY_PRE" | tr -d ' \t\r\n')"
  [ "$VERIFY_PRE_SZ" = "$EXPECTED_ABL_SIZE" ] || \
    fail "Prefix extract size mismatch ($VERIFY_PRE_SZ vs $EXPECTED_ABL_SIZE)"
  VERIFY_PRE_SHA="$(sha256sum "$VERIFY_PRE" | awk '{print $1}')"
  [ "$VERIFY_PRE_SHA" = "$EXPECTED_ABL_SHA256" ] || \
    fail "Prefix read-back SHA-256 MISMATCH!"

  if command -v cmp >/dev/null 2>&1; then
    cmp "$PADDED_ABL" "$VERIFY_FULL" || fail "cmp byte-for-byte comparison FAILED!"
  fi

  echo "[OK] Uncached full-partition read-back verified ($PART_BYTES B, SHA-256 OK)!"
  echo "ABL_VERIFY_OK"
fi

# Read-only sanity check on EFISP (PE/COFF 'MZ' = 4d5a)
if [ -b "$EFISP_DEV" ]; then
  EFISP_MAGIC="$(head -c 2 "$EFISP_DEV" 2>/dev/null | od -An -tx1 | tr -d ' \t\r\n' | tr 'A-F' 'a-f')"
  if [ "$EFISP_MAGIC" = "4d5a" ]; then
    echo "[OK] efisp check: EFI PE header (MZ) intact (EFISP_PE_HEADER_OK)"
  else
    echo "[WARN] efisp header is '${EFISP_MAGIC:-empty}' (expected 4d5a 'MZ')!"
    echo "       GBL chainload payload may have been modified; inspect efisp before rebooting."
  fi
else
  echo "[WARN] /dev/block/by-name/efisp not found."
fi

echo "--------------------------------------------"
echo "[DONE] Safe to reboot once KSU Inactive Slot install is also complete."
echo "[FALLBACK] If slot $INACTIVE_SLOT fails to boot:"
echo "  1. Android A/B auto-falls back to slot $ACTIVE_SLOT after failed attempts, OR"
echo "  2. Hold Vol+ on vibrate -> GBL Fastboot:"
echo "     fastboot set_active $ACTIVE_LETTER && fastboot reboot"
echo "============================================"
exit 0
