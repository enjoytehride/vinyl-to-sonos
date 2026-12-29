# Vinyl to Sonos: stream your turntable with a Raspberry Pi

![Blue 3D-printed case for the Raspberry Pi on a wooden table next to a turntable (rendered image)](images/vinyl-to-sonos.jpg)

Put on a record and Sonos starts playing by itself. Lift the needle and it stops again.

This adds a line-in to Sonos speakers that don't have one, like the Sonos Arc. A Raspberry Pi Zero 2 W picks up the sound of your record player and streams it over Wi-Fi. It should also work with a CD player, cassette deck or anything else with a line or headphone output.

**Full guide with pictures:** [English (PDF)](Guide-EN.pdf) | [Deutsch (PDF)](Anleitung-DE.pdf)

**3D-printed case:** [Download on MakerWorld](https://makerworld.com/en/models/3964200-vinyl-line-in-to-sonos-streamer-case)

Based on ["Vinyl on Sonos" by Will Kapcio](https://whiskeykilo.pages.dev/posts/vinyl_on_sonos/).

## What you need

- Raspberry Pi Zero 2 W with pin header (Zero 2 WH)
- Raspiaudio Ultra++ sound card
- microSD card and micro USB power supply, 5 V / 2.5 A
- cable from your turntable to a 3.5 mm jack
- turntable with a built-in preamp, or a separate phono preamp
- Sonos speaker

**The Pi and the Sonos speaker have to be in the same home network.** The guest Wi-Fi usually won't work, and the Pi only does 2.4 GHz.

## 3D-printed case

The case in the picture fits the Raspberry Pi Zero 2 W with the Raspiaudio Ultra++ on top. It prints in two parts and needs no screws.

**Download on MakerWorld:** [Vinyl & Line-In to Sonos Streamer Case](https://makerworld.com/en/models/3964200-vinyl-line-in-to-sonos-streamer-case)

## Setup

1. Write Raspberry Pi OS Lite (64-bit) to the card. Use `vinyl` as the name, add a user and your Wi-Fi, and turn on SSH.
2. Put everything together, plug the turntable into **Line in** and connect the power.
3. After two minutes, enter these lines one at a time. `NAME` is your user name, `Living Room` your room in the Sonos app.

```
scp vinyl-setup.sh NAME@vinyl.local:
ssh NAME@vinyl.local
sudo bash vinyl-setup.sh "Living Room"
```

If the script asks for a restart, restart the Pi and enter the last two lines again. When it says `DONE`, put on a record.

## FAQ

Click a question to open the answer.

<details>
<summary><b>Sonos says my Wi-Fi is unreliable, or the music drops out</b></summary>

For me it wasn't the Wi-Fi. Recording overloaded the Pi, so part of the music was missing. The script now records in larger blocks, and that fixed it. If it still happens, move the Pi closer to the router.

</details>

<details>
<summary><b>It's too quiet or distorted</b></summary>

The script already adds 10 dB, because mine was too quiet. To change it, edit `volume=10dB` in `/etc/systemd/system/vinyl-stream.service` and restart the Pi.

</details>

<details>
<summary><b>The music plays in the wrong room</b></summary>

Run the script again with the right room name:

```
sudo bash vinyl-setup.sh "Kitchen"
```

</details>

<details>
<summary><b><code>vinyl.local</code> isn't found</b></summary>

Use the IP address of the Pi, you'll find it in your router. With a FRITZ!Box, `vinyl.fritz.box` works as well.

</details>

<details>
<summary><b>There's no sound at all</b></summary>

Open `http://vinyl.local:8000/vinyl.mp3` in your browser while a record is playing. If it's silent there too, check that the cable is in **Line in** and the turntable is set to line level.

</details>

<details>
<summary><b>I hear it in the browser, but Sonos doesn't start</b></summary>

Check the room name. This shows which rooms were found:

```
sudo journalctl -u vinyl-sonos -n 20
```

If there are none, the Pi and the speaker are probably not in the same network.

</details>

<details>
<summary><b>Do I need TuneIn?</b></summary>

No. Only if you also want to start the stream by hand in the Sonos app. The guide shows how.

</details>

<details>
<summary><b>Why is the sound late?</b></summary>

Sonos buffers a few seconds. That's fine for music, but not for TV or games.

</details>

## Good to know

- Anyone in your home network can open the stream.
- So far tested with a turntable and a Sonos Arc only.
- The script and the 3D model were generated with AI (Claude) and come without warranty.
- Not affiliated with Sonos, Raspberry Pi or Raspiaudio.
