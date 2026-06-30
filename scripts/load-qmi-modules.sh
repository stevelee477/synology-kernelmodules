#!/bin/sh
set -eu

MODULE_DIR="${MODULE_DIR:-/lib/modules/qmi-modem}"
SYSTEM_MODULE_DIR="${SYSTEM_MODULE_DIR:-/lib/modules}"

load_module() {
  path="$1"
  name="$(basename "$path" .ko | tr '-' '_')"

  if lsmod | awk '{print $1}' | grep -qx "$name"; then
    echo "already loaded: $name"
    return 0
  fi

  if [ ! -f "$path" ]; then
    echo "missing: $path" >&2
    return 1
  fi

  echo "loading: $path"
  insmod "$path"
}

module_path() {
  module="$1"
  if [ -f "$MODULE_DIR/$module" ]; then
    printf '%s\n' "$MODULE_DIR/$module"
  elif [ -f "$SYSTEM_MODULE_DIR/$module" ]; then
    printf '%s\n' "$SYSTEM_MODULE_DIR/$module"
  else
    printf '%s\n' "$MODULE_DIR/$module"
  fi
}

# usbnet depends on mii. Some DSM builds already ship mii/usbnet/cdc_ether,
# so prefer system copies when present and use compiled copies as fallback.
for module in \
  mii.ko \
  cdc-wdm.ko \
  usbnet.ko \
  cdc_ether.ko \
  cdc_ncm.ko \
  cdc_mbim.ko \
  qmi_wwan.ko \
  usbserial.ko \
  usb_wwan.ko \
  option.ko \
  qcserial.ko \
  qcaux.ko; do
  load_module "$(module_path "$module")"
done

echo "QMI/MBIM USB modem modules loaded."
