# Vinyl to Sonos

![Blue 3D-printed case for the Raspberry Pi on a wooden table next to a turntable (rendered image)](images/vinyl-to-sonos.jpg)

Put on a record and Sonos starts playing by itself. A Raspberry Pi Zero 2 W with a Raspiaudio Ultra++ sound card turns the sound of a turntable into an MP3 stream in your home network and starts and stops your Sonos speaker.

This project is based on ["Vinyl on Sonos" by Will Kapcio](https://whiskeykilo.pages.dev/posts/vinyl_on_sonos/). The setup script was written for this build.

**Step-by-step guide:** [English (PDF)](Guide-EN.pdf) | [Deutsch (PDF)](Anleitung-DE.pdf)

## What you need

- Raspberry Pi Zero 2 W with pin header (sold as Zero 2 WH)
- Raspiaudio Ultra++
- microSD card and a micro USB power supply, 5 V / 2.5 A
- a cable from your player to a 3.5 mm jack, for turntables usually RCA to 3.5 mm
- for a turntable, a built-in preamp or a separate phono preamp
- a Sonos speaker
- a computer to write the memory card and run the setup

## Network

The Pi and the Sonos speaker have to be **in the same home network**. The guest Wi-Fi usually won't work, because it's kept separate from everything else.

The Pi Zero 2 W only does 2.4 GHz Wi-Fi. The speaker can be on 5 GHz or on a cable, as long as it's the same network.

## Setup

1. Write Raspberry Pi OS Lite (64-bit) to the card with Raspberry Pi Imager. In the settings, use `vinyl` as the name, add a user and your Wi-Fi, and turn on SSH.
2. Put the sound card on the Pi, plug your player into **Line in**, then connect the power.
3. Wait about two minutes and enter these lines one at a time, in the folder where you saved `vinyl-setup.sh`. Replace `NAME` with your user name and `Living Room` with your room as it's called in the Sonos app.

```
scp vinyl-setup.sh NAME@vinyl.local:
ssh NAME@vinyl.local
sudo bash vinyl-setup.sh "Living Room"
```

If the script asks for a restart, restart the Pi and enter the last two lines again. You're finished when it says `DONE`.

Now put on a record. Sonos should start after a few seconds.

## How it works

- `arecord` records the line input, `ffmpeg` makes it louder and turns it into a 320 kbit/s MP3, and Icecast puts the stream into your network.
- A small Python program listens to the stream. After about a second of music it tells Sonos to play. After 45 seconds of silence it stops.
- If the TV was on before, the soundbar goes back to the TV sound.

## FAQ

Most of these are problems I ran into myself, with what fixed them.

### The Sonos app says my Wi-Fi is unreliable, or the music keeps dropping out

I had this too, and it wasn't the Wi-Fi. The first version recorded with `ffmpeg` directly, which overloaded the Pi. About a fifth of the music never made it into the stream, and Sonos blamed the network.

The script now records with `arecord` in large blocks. The load for recording went from 122 % to about 18 % of one processor core, and the dropouts were gone. The script also turns off Wi-Fi power saving. If it still happens to you, move the Pi closer to the router or a repeater.

### It's too quiet, or it sounds distorted

Mine was far too quiet at first. Turning up the input of the sound card hardly helped, so the script now adds 10 dB in the stream, with a limiter against distortion.

If that doesn't suit your player, change `volume=10dB` in `/etc/systemd/system/vinyl-stream.service` and restart the Pi. If you go much lower or higher, you may have to adjust the start and stop levels too, see below.

### The music plays in the wrong room

At first my record came out of the soundbar in the bedroom, because the script simply took the first one it found. That's why you now give it the room name. To change the room, run the script again with the new name:

```
sudo bash vinyl-setup.sh "Kitchen"
```

### Sonos doesn't start, but I can hear the stream in the browser

The room name is probably different from the one in the Sonos app. The log shows which rooms were found:

```
sudo journalctl -u vinyl-sonos -n 20
```

If it finds none, check that the Pi and the speaker are in the same network. You can also give the script the IP address of the speaker instead of the room name.

### vinyl.local isn't found

That didn't work on my computer either. Use the IP address of the Pi instead, you'll find it in your router. With a FRITZ!Box, `vinyl.fritz.box` works as well.

### Nothing shows up when I type my password

That's normal, not even dots appear. Just type it and press Enter.

### There's no sound in the browser either

Open `http://vinyl.local:8000/vinyl.mp3` while a record is playing. If it's silent, check that the cable is in **Line in** and that your turntable is set to line level. Without a built-in preamp you need a phono preamp in between.

### It doesn't start or stop by itself

Every player has a different level. This shows you yours, press Ctrl+C to end it:

```
sudo systemctl stop vinyl-sonos
sudo SHOW_LEVELS=1 /opt/vinyl/venv/bin/python /opt/vinyl/vinyl_sonos.py
```

In `/opt/vinyl/vinyl_sonos.py`, `LOUD` has to be below the level of the music and `QUIET` above the noise without a record. Then restart the Pi.

### Do I need the TuneIn app?

No, the automatic start works without it. You only need TuneIn if you also want to save the stream as a favorite and start it by hand in the Sonos app. The guide shows how.

### Why is the sound late?

Sonos buffers the stream for a few seconds. That's fine for music, but not for TV or games. If your turntable has its own speakers, turn them down, or you'll hear everything twice.

### Does it work with other players?

It should, as long as they have a line or headphone output. I've only tried it with my turntable and a Sonos Arc so far.

## Good to know

- For your home network only: anyone in the same network can open the stream.
- If you run the script again, it overwrites your own changes to the volume and the levels.
- The script was generated with AI (Claude) and comes without warranty.
- Not affiliated with Sonos, Raspberry Pi or Raspiaudio.
