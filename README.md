# Vinyl to Sonos

Put on a record and Sonos starts playing by itself. A Raspberry Pi Zero 2 W with a Raspiaudio Ultra++ sound card turns the sound of a turntable into an MP3 stream in your home network and starts and stops your Sonos speaker.

This project is based on ["Vinyl on Sonos" by Will Kapcio](https://whiskeykilo.pages.dev/posts/vinyl_on_sonos/). The setup script was written for this build.

## Setup

The full steps, from the memory card to the first record, are in the guide: [English](Guide-EN.pdf) | [Deutsch](Anleitung-DE.pdf)

In short, with Raspberry Pi OS Lite (64-bit) on the Pi and SSH turned on. Replace `NAME` with your user name and `Living Room` with your room as it's called in the Sonos app:

```
scp vinyl-setup.sh NAME@vinyl.local:
ssh NAME@vinyl.local
sudo bash vinyl-setup.sh "Living Room"
```

If the script asks for a restart, restart the Pi and enter the last two lines again.

## Good to know

- The sound arrives a few seconds late. That's fine for music, but not for TV or games.
- Tested with a turntable and a Sonos Arc. Other players with a line or headphone output should work the same way.
- For your home network only: anyone in the same network can open the stream.
- The script was generated with AI (Claude) and comes without warranty.
- Not affiliated with Sonos, Raspberry Pi or Raspiaudio.

## Deutsch

Platte auflegen, und Sonos spielt von selbst los. Wie ihr alles einrichtet, steht Schritt für Schritt in der [Anleitung](Anleitung-DE.pdf).
