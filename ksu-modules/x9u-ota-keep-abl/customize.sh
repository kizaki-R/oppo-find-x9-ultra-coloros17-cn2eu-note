#!/system/bin/sh
# Install-time safety checks for OPPO Find X9 Ultra (25021 / 25022 / 25211)

PATH="$PATH:/data/adb/ksu/bin:/data/adb/ap/bin:/system/bin:/vendor/bin"
EXPECTED_ABL_SHA256="4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d"
EXPECTED_ABL_SIZE=278328

get_prj_id() {
  for KEY in ro.boot.prjname ro.boot.project_name ro.boot.prjid ro.boot.project_id ro.product.prjname; do
    VAL="$(getprop "$KEY" 2>/dev/null | tr -d '\r\n')"
    if [ -n "$VAL" ]; then
      printf '%s' "$VAL"
      return 0
    fi
  done
  return 1
}

ui_print "========================================="
ui_print " X9U OTA Keep ABL (GBL Guard) v1.0"
ui_print "========================================="

PRJ="$(get_prj_id)"
case "$PRJ" in
  25021|25022|25211)
    ui_print "- Project ID verified: $PRJ"
    ;;
  *)
    abort "! Unsupported Project ID: ${PRJ:-unknown}. Strictly for OPPO Find X9 Ultra."
    ;;
esac

ABL_FILE="$MODPATH/payload/abl.img"
if [ ! -f "$ABL_FILE" ] || [ -L "$ABL_FILE" ]; then
  abort "! Missing or symlinked payload/abl.img inside module package."
fi

ACTUAL_SIZE="$(wc -c < "$ABL_FILE" | tr -d ' \t\r\n')"
if [ "$ACTUAL_SIZE" != "$EXPECTED_ABL_SIZE" ]; then
  abort "! payload/abl.img size mismatch: got $ACTUAL_SIZE, expected $EXPECTED_ABL_SIZE."
fi

ACTUAL_SHA="$(sha256sum "$ABL_FILE" | awk '{print $1}')"
if [ "$ACTUAL_SHA" != "$EXPECTED_ABL_SHA256" ]; then
  abort "! payload/abl.img SHA-256 mismatch: $ACTUAL_SHA"
fi

chmod 0755 "$MODPATH/action.sh"
chmod 0644 "$ABL_FILE"

ui_print "- Embedded 16.0.6 abl.img verified (278328 B, SHA-256 OK)"
ui_print "- Safety guards: MBN ARB=0 gate, mksh 32-bit overflow guard, lockfile, cache-flushed readback"
ui_print "- Usage after Full OTA (BEFORE rebooting):"
ui_print "  1. Finish Full OTA (do NOT tap Restart)"
ui_print "  2. In SukiSU/KSU: Install -> Install to Inactive Slot"
ui_print "  3. In Modules tab: tap Action on this module"
ui_print "  4. Confirm ABL_VERIFY_OK + EFISP_PE_HEADER_OK, then reboot"
