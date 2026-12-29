<div align="center">

# 🎵 Cliamp for Omarchy

**Your terminal music player, without the terminal.**
Search, play and keep listening, straight from the Omarchy bar.

<img src="docs/hero.gif" width="400" alt="The player popup with a spectrum visualizer moving over the cover art">

`autoplay` · `no terminal needed` · `follows your theme` · `10 languages`

</div>

---

## Why this one

- **It never runs out of music.** Switch Autoplay on and, when the last song in your queue starts and it is a YouTube song, related songs from YouTube's Mix are added, the way YouTube autoplay works.
- **No terminal to keep open.** The popup starts cliamp in the background, and can pick up where you left off.
- **Faster song starts.** About 3.8 s instead of 15–20 s in [our tests](docs/RESEARCH.md#why-songs-were-slow-to-start).
- **Everything in one popup.** Queue, browse, lyrics, equalizer and keyboard control.

<div align="center">
<img src="docs/tour.gif" width="400" alt="Moving between the Playing, Queue, Browse and EQ tabs">
</div>

## Screenshots

| Now playing | Queue | Search |
|:---:|:---:|:---:|
| <img src="docs/playing.png" width="260" alt="Now playing page"> | <img src="docs/queue.png" width="260" alt="Queue with the current song highlighted"> | <img src="docs/search.png" width="260" alt="Search results"> |
| **Equalizer** | **Browse** | **Shortcuts** |
| <img src="docs/eq.png" width="260" alt="Ten band equalizer with presets"> | <img src="docs/browse.png" width="260" alt="Radio playlists"> | <img src="docs/help.png" width="260" alt="Keyboard shortcuts"> |

### Visualizer, your way

Click it to change style (bars, mirrored, dots, peaks, blocks, wave, area, radial), or switch it off with the button on the cover.

| Bars | Mirrored | Dots | Off |
|:---:|:---:|:---:|:---:|
| <img src="docs/playing.png" width="200" alt="Bars"> | <img src="docs/mirrored.png" width="200" alt="Mirrored bars"> | <img src="docs/dots.png" width="200" alt="Dots"> | <img src="docs/visoff.png" width="200" alt="Visualizer off"> |

### You always know what is happening

<div align="center">
<img src="docs/loading.gif" width="400" alt="Skipping a song shows a loading spinner until it plays">
</div>

## Also in the popup

- **Add to playlist** (`L`): save the current song to a new or existing cliamp playlist.
- **Audio output** (`O`): choose a speaker or headphones, or follow the system default.
- **Resume last session:** after cliamp quits, reload the queue at the song and position you were on.
- **Other players:** when cliamp is quiet and a browser or another app is playing, pause or skip it from here.
- **Scroll on the bar icon** to skip.

The player is started at PipeWire's sample rate, so it does not resample on the way out.

## Install

Needs [Omarchy](https://omarchy.org) with its shell, [`cliamp`](https://github.com/bjarneo/cliamp) 3.x, `yt-dlp` and `python3`.

```bash
omarchy plugin add https://github.com/rishabhpawani/omarchy-cliamp --enable
```

Click the music note in the bar. Right-click it to play or pause, scroll on it to skip.

## Update and remove

```bash
omarchy plugin update rishabhpawani.cliamp
omarchy plugin remove rishabhpawani.cliamp
```

Removing the plugin leaves a background player running if you started one; stop it with `cliamp quit`. Its saved settings and last session can go too: `rm ~/.local/state/omarchy/rishabhpawani.cliamp-autoplay*`.

## Keyboard

Press `?` in the popup to see the keys for the page you are on.

| Key | Action | Key | Action |
|---|---|---|---|
| `Space` | play / pause | `S` `R` | shuffle, repeat |
| `←` `→` | seek 10 s | `F` `A` | favorite, autoplay |
| `+` `-` | volume | `V` | visualizer style |
| `N` `P` | next, previous | `/` | search |
| `1`–`5` | switch page | `Esc` | back / close |
| `O` | audio output | `L` | add to playlist |

### Keybindings

These commands work without opening the popup, so you can bind them in Hyprland:

```bash
omarchy-shell cliamp toggle     # also: next previous shuffle repeat favorite autoplay open
```

For example, to open the popup with `Super + Ctrl + M`, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "Cliamp", "omarchy-shell cliamp open")
```

## Is it light?

Measured on an i7-1165G7 while streaming a YouTube song:

| Part | Memory (PSS) | CPU, one core |
|---|---:|---:|
| cliamp player | 31–47 MB | about 1–2% |
| ffmpeg (decoding) | 32–38 MB | under 1% |
| `yt-dlp`, only while a song loads | up to 72 MB | brief burst |

So roughly **65–85 MB while playing**. The plugin talks to cliamp over its control socket, so it starts no helper process just to follow the player or feed the visualizer. The cost of drawing the popup inside the Omarchy shell was not measured.

## What goes over the network

- Search, autoplay and playback use YouTube through `yt-dlp`.
- Autoplay only continues from songs that already stream from YouTube. Titles and artists of local files, radio and other sources are never sent there.
- Cover art for YouTube songs is loaded from `i.ytimg.com`.
- Lyrics are off until you turn them on in the Lyrics tab; cliamp then looks them up online by title and artist, including for local songs.
- Radio and podcasts are fetched by cliamp itself.

Autoplay is off until you turn it on with the switch on the Playing page.

## Good to know

- The faster start applies to the player this plugin launches, not one you opened yourself. It tries YouTube's `visionos` client and falls back to the normal one. YouTube may change this at any time.
- Autoplay waits while repeat is on, and may not trigger reliably with shuffle.
- Cover art for other sources appears only if cliamp has a local cover file.
- Translations other than English have not been checked by native speakers.

## Research

Before publishing we read the code of 29 other cliamp widgets and apps. [See what we found →](docs/RESEARCH.md)

## Credits

Built on [cliamp](https://github.com/bjarneo/cliamp). The songs and covers in the screenshots are from [NoCopyrightSounds](https://ncs.io) releases and belong to their owners.

MIT licensed.
