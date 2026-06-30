#!/bin/sh
set -eu

VID="${VID:-2c7c}"
PID="${PID:-0125}"
DEVICE="${DEVICE:-}"
QMI_INTERFACE="${QMI_INTERFACE:-4}"
SERIAL_INTERFACES="${SERIAL_INTERFACES:-0 1 2 3}"

find_device() {
  for device in /sys/bus/usb/devices/*; do
    [ -f "$device/idVendor" ] || continue
    [ -f "$device/idProduct" ] || continue
    if [ "$(cat "$device/idVendor")" = "$VID" ] &&
       [ "$(cat "$device/idProduct")" = "$PID" ]; then
      basename "$device"
      return 0
    fi
  done
  return 1
}

unbind_interface() {
  iface="$1"
  if [ -L "/sys/bus/usb/devices/$iface/driver" ]; then
    echo "$iface" > "/sys/bus/usb/devices/$iface/driver/unbind"
  fi
}

bind_usb_driver() {
  driver="$1"
  iface="$2"
  if [ -e "/sys/bus/usb/drivers/$driver/new_id" ]; then
    echo "$VID $PID" > "/sys/bus/usb/drivers/$driver/new_id" 2>/dev/null || true
  fi
  echo "$iface" > "/sys/bus/usb/drivers/$driver/bind"
}

bind_serial_driver() {
  if [ -e /sys/bus/usb-serial/drivers/option1/new_id ]; then
    echo "$VID $PID" > /sys/bus/usb-serial/drivers/option1/new_id 2>/dev/null || true
  fi
}

if [ -z "$DEVICE" ]; then
  DEVICE="$(find_device)"
fi

echo "binding USB device $DEVICE ($VID:$PID)"

qmi_iface="$DEVICE:1.$QMI_INTERFACE"
unbind_interface "$qmi_iface"
bind_usb_driver qmi_wwan "$qmi_iface"

for number in $SERIAL_INTERFACES; do
  unbind_interface "$DEVICE:1.$number"
done
bind_serial_driver

echo "Current bindings:"
for iface in /sys/bus/usb/devices/"$DEVICE":*; do
  [ -e "$iface" ] || continue
  printf '%s ' "$(basename "$iface")"
  if [ -L "$iface/driver" ]; then
    readlink "$iface/driver"
  else
    echo "none"
  fi
done

echo "Devices:"
ls -l /dev/cdc-wdm* /dev/ttyUSB* /dev/ttyACM* 2>/dev/null || true
