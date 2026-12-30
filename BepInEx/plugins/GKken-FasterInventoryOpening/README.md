# GKken-FasterInventoryOpening

A small client mod for SPT 5.0.0 and 5.0.1 that makes the hitch when opening the inventory shorter.

## What it does

Each time you open the inventory, the game builds the slot views for rig, pockets, backpack and secure container from scratch, all four in one frame. When you close the inventory, it throws them away.

This mod builds the same four views beforehand, one at a time with short pauses, and hands them to the game when the inventory opens. Filling, showing and removing them is still done by the game. If no prepared view is available, or if the mod runs into an error, the game does it the original way.

## Measured effect

Clean SPT 5.0.0 install, no other mods, one Factory raid, same spot, switching the mod on and off in between.

Opening the inventory causes two slow frames in a row. The mod shortens the longer one.

| Mod | Times opened | Slowest frame (median) | Both slow frames together (median) |
|---|---|---|---|
| on | 10 | 23.1 ms | 45.6 ms |
| off | 10 | 48.4 ms | 69.5 ms |
| on | 10 | 21.7 ms | 42.9 ms |
| off | 8 | 48.5 ms | 70.2 ms |

So the slowest frame was about half as long, and the whole hitch about 35-40 % shorter. This is not a higher average FPS, and closing the inventory takes as long as before.

On a clean SPT 5.0.1 the result was the same: slowest frame 25-28 ms with the mod and 50 ms without it, both slow frames together 45-51 ms and 70-71 ms (16 times each, alternating).

With Fika 3.0.0 and many other mods, an earlier private build with the same logic took 37-39 ms instead of about 62 ms.

- The first opening in a raid is slower than the later ones, also with this mod. Its slowest frame took up to 97 ms with many other mods. The first opening was not measured properly on the clean install.
- The work is moved, not removed: building one view took about 6-14 ms. After you open the inventory, the mod builds replacements, at most one every 0.4 seconds, starting about a second later.
- Measured on one PC only: Linux with Proton, Ryzen 7 7800X3D, 61 GB RAM, RTX 5090. The clean install ran at 1920x1080 with the default graphics settings, which are low. Your numbers will differ.
- **Looting a dead body** needs a second set of four views. This worked and both sides showed correctly, tested only together with Fika. The slowest frame was 57-82 ms in a few tries, with no comparison without the mod.
- If you open it again within about 2.5 seconds, the prepared views can run out and the game builds them itself. Those openings are about as slow as without the mod.
- **Not tested:** native Windows.

## Requirements

- SPT 5.0.0 or 5.0.1 (with the BepInEx that comes with it)
- No other mods needed

## Installation

1. Close the game.
2. Open the archive and copy its `BepInEx` folder into your SPT folder (the one that contains `EscapeFromTarkov.exe`).
3. Check that this file exists: `BepInEx/plugins/GKken-FasterInventoryOpening/GKken-FasterInventoryOpening.dll`
4. Start the game as usual. `BepInEx/LogOutput.log` should contain the line `Ready, enabled: True`.

## Settings

The file `BepInEx/config/com.gkken.fasterinventoryopening.cfg` is created on the first start. You can also change the setting in the F12 menu.

| Section | Key | Default | Meaning |
|---|---|---|---|
| General | Enabled | true | Creates the slot views in advance. `false` = same behaviour as without this mod. |

## Uninstall

Close the game, then delete the folder `BepInEx/plugins/GKken-FasterInventoryOpening` and the file `BepInEx/config/com.gkken.fasterinventoryopening.cfg`. The mod does not change your profile.

## Compatibility

- Fika: ran with Fika 3.0.0, both as a client of a headless host and hosting the raid on the same PC. Not required: it also ran on a clean SPT 5.0.0 without Fika.
- Mods that change `ContainersPanel.InstantiateSlotView` or the container slots of the inventory may conflict.

## Privacy

No network access and no data collection. The only file of its own is the config file above; its few log lines go to the normal BepInEx log.

## Building from source

You need the .NET 10 SDK and an SPT install that has been started once, so that `BepInEx/interop` exists. In the source folder run:

    dotnet build -c Release -p:SPT="C:\SPT"

`SPT` is the path to the folder that contains `BepInEx`. The result is `bin/Release/net10.0/GKken-FasterInventoryOpening.dll`. No game files are copied.

## Licence and credits

MIT, see `LICENSE`. The code was written with AI assistance (Claude). The released DLL was tested in game on a clean SPT 5.0.1. The same code was tested on a clean SPT 5.0.0 and together with Fika before the mod got its current name.
