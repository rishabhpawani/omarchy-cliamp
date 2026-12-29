# Research notes

Done on 26 December 2026, before publishing. Seven more projects were added on 29 December.

## What other projects offer

We read the code of 29 cliamp widgets and apps for Omarchy, plus 3 cliamp autoplay add-ons. Nothing was run, so `–` means we found no evidence, not proof that a feature is missing. These projects change; please check them directly, and open an issue if we got something wrong.

| Feature | Others that have it fully (of 29) |
|---|---:|
| Play, pause, next, previous | 25 |
| Shuffle and repeat | 17 |
| Seek / volume | 15 / 17 |
| Visualizer | 18 |
| Song search | 10 |
| Starts without a terminal | 11 |
| Keyboard control | 11 |
| Album art | 13 |
| Browse playlists or radio | 8 |
| Queue view and editing | 6 |
| Favorites or history | 5 |
| Lyrics / translations | 4 / 3 |
| Paste a URL | 2 |
| Equalizer controls | 1 |
| Autoplay related songs | 0 |

The three autoplay add-ons ([yt-radio](https://github.com/Cache21/cliamp-plugin-yt-radio), [youtube-autoplay](https://github.com/gjermundgaraba/cliamp-plugin-youtube-autoplay), [autoplay](https://github.com/gaurabxkc/cliamp-plugin-autoplay)) are written in Lua. cliamp's [plugin docs](https://github.com/bjarneo/cliamp/blob/main/docs/plugins.md) say current versions ignore Lua files.

### Full table
| Project | Transport | Seek | Volume | Search | URL | Queue | Autoplay | NoTerminal | Visualizer | Art | Lyrics | Browse | EQ | Shuffle/repeat | Fav/history | Keys | Translations |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **this plugin** | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes | yes |
| thisisgm/omarchy-cliampui | yes | part | yes | yes | – | – | – | part | yes | yes | yes | part | – | yes | – | yes | – |
| janrenz/omarchy-cliamp | yes | yes | yes | yes | – | yes | – | yes | yes | yes | – | yes | part | yes | yes | yes | yes |
| majesticio/omarchy-cliamped-plugin | yes | yes | yes | yes | – | yes | – | yes | yes | – | yes | yes | part | yes | yes | yes | – |
| Cache21/omarchy-cliamp | yes | yes | yes | yes | – | part | part | – | yes | yes | – | – | – | yes | – | part | – |
| bscott/cliamp-oma-plugin | yes | – | – | – | – | – | – | – | yes | yes | – | – | – | – | – | part | – |
| zfrench661/omarchy-cliamp | yes | yes | – | yes | – | yes | – | part | yes | yes | – | yes | – | yes | part | part | part |
| derekross/llama | yes | yes | yes | – | yes | yes | – | yes | part | – | – | part | yes | yes | – | yes | – |
| jonnyace/omaamp | yes | yes | yes | – | yes | part | – | yes | part | – | – | part | – | yes | – | part | – |
| orsa86/omarchy-remote-cliamp | yes | yes | yes | yes | – | yes | – | yes | yes | part | yes | yes | part | yes | part | yes | – |
| davidmessenger123/omarchy-cliamp-widget | yes | yes | yes | yes | – | yes | – | yes | – | – | – | – | part | yes | yes | part | – |
| 0xd3d5ec/omarchy-player | yes | yes | yes | yes | – | part | – | yes | yes | part | – | yes | – | yes | – | yes | part |
| omarchy-QOL/omarchy-cliamp-control | – | – | – | – | – | – | – | – | – | – | – | – | – | – | – | part | – |
| BibekBhusal0/omarchy-better-media | yes | yes | – | – | – | – | – | – | – | yes | – | – | – | yes | – | yes | – |
| dylanmccavitt/omarchy-cliamp-player | yes | yes | yes | – | – | – | – | – | yes | – | – | – | – | yes | – | part | – |
| miguelRibeir0/omarchy-cliamp-nowplaying | yes | – | yes | – | – | part | – | – | – | – | – | – | – | part | – | yes | – |
| dcoffline/omarchy-cliamp-deck | yes | yes | yes | yes | – | part | – | yes | – | – | – | yes | – | yes | part | part | yes |
| mattwolfgang/simple-cliamp-bar-controls | yes | – | – | – | – | – | – | – | – | yes | – | – | – | – | – | – | yes |
| Rusya13/omarchy-cliamp | yes | – | yes | – | – | part | – | – | yes | – | – | part | part | – | – | – | – |
| CallMeBakugo/omarchy-cliamp | part | – | – | – | – | – | – | part | – | – | – | – | – | – | – | – | – |
| RobbieUK1/omarchy-cliamp | yes | – | – | yes | – | – | – | – | – | – | – | yes | – | – | yes | yes | – |
| mapennbsd/omarchy-cliamp-vis | yes | – | – | – | – | – | – | – | yes | – | – | – | – | – | – | part | – |
| alexwest1981/CliampBar | yes | part | yes | – | – | – | – | yes | yes | yes | – | – | part | yes | – | – | – |
| ehlxr/omarchy-cliampui | yes | yes | yes | part | – | part | – | yes | yes | yes | yes | part | – | yes | – | yes | part |
| gaboxarg/cliamp-widget | yes | – | part | part | – | – | – | part | – | yes | – | part | – | – | – | – | – |
| ollieedgeley/quickshell-cliamp-visualiser | – | – | – | – | – | – | – | – | yes | – | – | – | – | – | – | – | – |
| resn3t/humline | yes | yes | yes | – | – | – | – | – | yes | yes | – | yes | – | yes | part | yes | – |
| RidgetopAi/wobble-party | – | – | – | – | – | – | – | – | yes | yes | – | – | – | – | – | part | – |
| ShravyaKudlu/omarchy-plugin-resonance | yes | – | – | part | – | – | – | yes | yes | yes | – | part | – | part | yes | part | – |
| swapnasishg/omarchy-cliamp | yes | yes | yes | – | – | part | – | – | yes | – | – | – | – | yes | – | – | part |

Notes on this plugin's row: album art covers YouTube songs and local cover files; translations are 10 languages.

## Why songs were slow to start

cliamp calls `yt-dlp` twice for each YouTube song: once to resolve the link, once to stream it. With the default client, YouTube also asked `yt-dlp` to sleep 4–5 seconds before downloading.

| Client | Time to first audio data, one video |
|---|---:|
| default | 11.2 s |
| `visionos` | 2.6 s |

Inside cliamp, from request to sound:

| | Before | After |
|---|---:|---:|
| First song | 19.8 s | 3.6 s |
| Skip after 20 s of play | 17.7 s | 3.8 s |
| Skip right away | 19.2 s | 7.1 s |
| Jump to another song | 15.0 s | 3.8 s |

`visionos` was refused (HTTP 403) for some videos, so [`bin/yt-dlp`](../bin/yt-dlp) falls back to the default client when no audio arrives. These are single runs on one connection, not a benchmark.
