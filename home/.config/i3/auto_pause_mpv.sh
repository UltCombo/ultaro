#!/bin/bash

# Pauses mpv while any other app plays audio and resumes it afterwards.
# Only resumes if this script paused it, so manual pauses are kept.

# Process binaries whose streams never pause mpv (regex alternation).
# Wine keeps a stream open even when silent.
IGNORE='mpv|wine64-preloader'

others_playing=0
paused_by_us=0

check() {
    local now=0
    pactl --format=json list sink-inputs | jq -e --arg ignore "^($IGNORE)$" \
        'any(.[]; .corked == false and ((.properties."application.process.binary" // "") | test($ignore) | not))' >/dev/null && now=1

    if [ "$now" = 1 ] && [ "$others_playing" = 0 ]; then
        if [ "$(playerctl -p mpv status 2>/dev/null)" = Playing ]; then
            playerctl -p mpv pause && paused_by_us=1
        fi
    elif [ "$now" = 0 ] && [ "$others_playing" = 1 ]; then
        if [ "$paused_by_us" = 1 ] && [ "$(playerctl -p mpv status 2>/dev/null)" = Paused ]; then
            playerctl -p mpv play
        fi
        paused_by_us=0
    fi
    others_playing=$now
}

# Restart the subscription if PulseAudio restarts.
while true; do
    {
        echo sink-input # Initial check.
        pactl subscribe
    } | grep --line-buffered -F "sink-input" | while read -r _; do check; done
    sleep 1
done
