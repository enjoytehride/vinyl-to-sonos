#!/usr/bin/env bash
# Turns a Raspberry Pi Zero 2 W with a Raspiaudio Ultra++ (WM8960) into a
# vinyl streamer for Sonos. Playback starts and stops by itself.
#
# Based on "Vinyl on Sonos" by Will Kapcio:
# https://whiskeykilo.pages.dev/posts/vinyl_on_sonos/
#
# Usage:    sudo bash vinyl-setup.sh "Living Room"
#           sudo bash vinyl-setup.sh 192.168.1.50      (example address)
# Give the room name exactly as in the Sonos app, or the speaker's IP address.
# Safe to run again, for example to change the room.
#
# For your home network only: anyone in the same network can open the stream.
# Generated with AI (Claude). Provided as is, without warranty.
set -euo pipefail

SPEAKER="${1:-}"
CARD=wm8960soundcard
CONFIG=/boot/firmware/config.txt

[ "$(id -u)" = 0 ] || { echo "Please run with sudo."; exit 1; }
RUN_USER="${SUDO_USER:-}"
[ -n "$RUN_USER" ] && [ "$RUN_USER" != root ] || { echo "Please run with sudo from a normal user account."; exit 1; }
if [ -z "$SPEAKER" ]; then
  echo 'Please name your Sonos room, for example: sudo bash vinyl-setup.sh "Living Room"'; exit 1
fi

echo "== 1/5 Installing packages (takes a few minutes)"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y icecast2 ffmpeg alsa-utils python3-venv python3-numpy python3-lxml

echo "== 2/5 Looking for the audio board"
if ! arecord -l | grep -q "$CARD"; then
  if grep -q '^dtoverlay=wm8960-soundcard' "$CONFIG"; then
    echo "The board is configured but was not found."
    echo "Power off, check that the board sits right on the pins, start again, rerun this script."
    exit 1
  fi
  printf '\n[all]\ndtoverlay=wm8960-soundcard\n' >> "$CONFIG"
  echo
  echo ">>> Board configured. Now run 'sudo reboot', then start this script AGAIN."
  exit 0
fi

echo "== 3/5 Line input on, microphones off"
for S in "Left L" "Right R"; do
  read -r SIDE K <<< "$S"
  for N in 1 2 3; do amixer -q -c "$CARD" sset "$SIDE Boost Mixer ${K}INPUT$N" off; done
  amixer -q -c "$CARD" sset "$SIDE Input Mixer Boost" off
  amixer -q -c "$CARD" sset "$SIDE Input Boost Mixer ${K}INPUT1" 0
  amixer -q -c "$CARD" sset "$SIDE Input Boost Mixer ${K}INPUT2" 0
  amixer -q -c "$CARD" sset "$SIDE Input Boost Mixer ${K}INPUT3" 7
done
amixer -q -c "$CARD" sset "ADC PCM" 195
alsactl store

echo "== 4/5 Setting up the stream"
PASSWORD="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
for F in source relay admin; do
  sed -i "s|<$F-password>.*</$F-password>|<$F-password>$PASSWORD</$F-password>|" /etc/icecast2/icecast.xml
done
systemctl enable icecast2
systemctl restart icecast2

install -m 600 /dev/null /etc/systemd/system/vinyl-stream.service
cat > /etc/systemd/system/vinyl-stream.service <<UNIT
[Unit]
Description=Vinyl stream
After=network-online.target icecast2.service sound.target
Wants=network-online.target

[Service]
User=$RUN_USER
SupplementaryGroups=audio
# arecord reads large blocks. With ffmpeg directly on ALSA the Pi Zero is overloaded and audio gets lost.
ExecStart=/bin/bash -c 'arecord -q -D plughw:CARD=$CARD,DEV=0 -t raw -f S16_LE -c 2 -r 48000 -F 100000 -B 1000000 | ffmpeg -loglevel warning -f s16le -ar 48000 -ac 2 -i - -af volume=10dB,alimiter=limit=0.9:level=false -c:a libmp3lame -b:a 320k -content_type audio/mpeg -f mp3 icecast://source:$PASSWORD@localhost:8000/vinyl.mp3'
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

echo "== 5/5 Setting up automatic playback"
mkdir -p /opt/vinyl
printf '%s\n' "$SPEAKER" > /opt/vinyl/speaker.txt
# Wi-Fi power saving causes dropouts
if [ -d /etc/NetworkManager/conf.d ]; then
  printf '[connection]\nwifi.powersave=2\n' > /etc/NetworkManager/conf.d/vinyl-wifi-powersave.conf
fi
iw dev wlan0 set power_save off 2>/dev/null || true
python3 -m venv --system-site-packages /opt/vinyl/venv
/opt/vinyl/venv/bin/pip install --quiet soco
cat > /opt/vinyl/vinyl_sonos.py <<'PY'
#!/usr/bin/env python3
"""Plays the turntable stream on Sonos as soon as there is music."""
import ipaddress
import os
import socket
import subprocess
import time

import numpy as np
import soco

LOUD = 2500          # level above this counts as music
QUIET = 800          # level below this counts as silence
START_AFTER = 1.0    # seconds of music before playback starts
STOP_AFTER = 45.0    # seconds of silence before playback stops
BLOCK = 0.1          # measuring window in seconds
SHOW_LEVELS = os.environ.get("SHOW_LEVELS") == "1"  # write levels to the log
SPEAKER_FILE = "/opt/vinyl/speaker.txt"


class Detector:
    def __init__(self):
        self.playing = False
        self.loud = 0.0
        self.quiet = 0.0

    def feed(self, level):
        """Returns 'start', 'stop' or None."""
        self.loud = self.loud + BLOCK if level >= LOUD else 0.0
        self.quiet = self.quiet + BLOCK if level <= QUIET else 0.0
        if not self.playing and self.loud >= START_AFTER - 0.01:
            self.playing = True
            return "start"
        if self.playing and self.quiet >= STOP_AFTER - 0.01:
            self.playing = False
            return "stop"
        return None


def find_speaker(name):
    try:
        return soco.SoCo(str(ipaddress.ip_address(name)))
    except ValueError:
        pass
    while True:
        rooms = {s.player_name: s for s in soco.discover(timeout=5) or []}
        for room, speaker in rooms.items():
            if room.casefold() == name.casefold():
                print(f"Found: {room} ({speaker.ip_address})", flush=True)
                return speaker
        print(f"No room named '{name}'. Rooms found: {', '.join(sorted(rooms)) or 'none'}", flush=True)
        time.sleep(10)


def own_ip(target):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.connect((target, 1400))
        return s.getsockname()[0]


def start(speaker):
    was_tv = speaker.is_playing_tv
    if not speaker.is_coordinator:
        speaker.unjoin()
        time.sleep(1)
    url = f"http://{own_ip(speaker.ip_address)}:8000/vinyl.mp3"
    speaker.play_uri(url, title="Vinyl", force_radio=True)
    return was_tv


def stop(speaker, was_tv):
    # Only step in if the record is still what is playing
    if "/vinyl.mp3" not in speaker.get_current_media_info()["uri"]:
        return
    speaker.stop()
    if was_tv:
        speaker.switch_to_tv()


def main():
    with open(SPEAKER_FILE, encoding="utf-8") as f:
        name = f.read().strip()
    speaker = find_speaker(name)
    detector = Detector()
    was_tv = False
    size = int(44100 * BLOCK) * 4
    while True:
        audio = subprocess.Popen(
            ["ffmpeg", "-loglevel", "error", "-rw_timeout", "5000000",
             "-i", "http://localhost:8000/vinyl.mp3",
             "-f", "s16le", "-ac", "2", "-ar", "44100", "-"],
            stdout=subprocess.PIPE)
        while len(data := audio.stdout.read(size)) == size:
            samples = np.frombuffer(data, dtype=np.int16).astype(np.float32)
            level = float(np.sqrt(np.mean(samples ** 2)))
            if SHOW_LEVELS:
                print(f"Level {level:.0f}", flush=True)
            event = detector.feed(level)
            if not event:
                continue
            print(event, flush=True)
            try:
                if event == "start":
                    was_tv = start(speaker)
                else:
                    stop(speaker, was_tv)
            except Exception as error:
                print(f"Sonos error: {error}", flush=True)
                if event == "start":
                    detector = Detector()  # try again
                    speaker = find_speaker(name)
        audio.kill()
        audio.wait()
        time.sleep(3)


if __name__ == "__main__":
    main()
PY

cat > /etc/systemd/system/vinyl-sonos.service <<UNIT
[Unit]
Description=Vinyl switches Sonos
After=network-online.target vinyl-stream.service
Wants=network-online.target

[Service]
User=$RUN_USER
ExecStart=/opt/vinyl/venv/bin/python /opt/vinyl/vinyl_sonos.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable vinyl-stream vinyl-sonos
systemctl restart vinyl-stream vinyl-sonos

echo
echo "DONE. Test in your browser: http://$(hostname).local:8000/vinyl.mp3"
echo "Then play a record: Sonos starts after about a second of music."
echo "Log: sudo journalctl -u vinyl-sonos -f"
