#!/bin/bash
sleep 1
timeout 2 modetest -M i915 -s 95@45:1920x1080 >/dev/null 2>&1
for bl in /sys/class/backlight/*; do
    [ -e "$bl/bl_power" ] && echo 0 > "$bl/bl_power"
    [ -e "$bl/max_brightness" ] && cat "$bl/max_brightness" > "$bl/brightness"
done
