# Leonida Yachts

![Leonida Yachts: the Yakuruna, the Dibnah and the CB69 in front of the skyline at dusk](images/cover.jpg)

A GTA VI story mode mod that gives Jason and Lucia a yacht to live on. Buy one on your phone, sail it yourself or let a captain do it, and sleep, cook, watch TV and change clothes aboard.

![Overview of all features](images/features.jpg)

## What you can do

### The captain
- **Sails for you.** Hire one by phone, set a waypoint or pick a destination. The same captain, with a voice, stays aboard.
- **Plans a route** around land, low bridges and other boats, and waits for bridges that open.
- **Listens from anywhere aboard:** stop, sail on, slower, faster.
- **Shows the course** as dots on your map, with distance, time and fuel needed.
- **Moors neatly** along a quay. Save a home berth with *Make this home* and return with *Take us home*.
- **Refuels on the way** when the tank will not last the trip.
- **Finds swim and dive spots** and lowers the SeaShark.
- **Brings the yacht to you** when you are standing on shore.

### Life aboard
- **Phone app:** everything about your yacht in four tabs: trip, places, aboard and yacht.
- **Seats:** chairs, couches and loungers work, also while sailing.
- **Partner:** joins you on the couch or in bed, and keeps busy on deck.
- **Sleeping:** the game's own bed scene in a double bed (Dibnah and Yakuruna), with the alarm, your phone and the TV within reach.
- **TV:** stays on while you walk, sit or sail. Five channels with sound.
- **Music:** a radio on board, and speakers you can place around the boat.
- **Wardrobe:** the game's own clothes menu, on board.
- **Cooking and drinks** at the hob, a grill or a bar.
- **Mood lights** that come on in the evening.
- **Parties:** up to 30 guests who dance and sit on every deck, also while sailing. Choose *Luxury party* (gowns and suits), *Swimwear party* or *Wild & Free* (club outfits and party lights), and switch whenever you like.
- **Washroom on the CB69:** walk in, freshen up at the basin, or use the mirror for the game's own hair, beard and make-up menu.
- **Fire table on the CB69:** light it and put it out.

### Your yacht
- **Three yachts:** the Dibnah, the CB69 and the Yakuruna, one at a time. Selling pays back 80% of the price.
- **Thrusters:** move sideways to moor, with sound and foam beside the hull.
- **Interior editor:** furnish the yacht from a top-down view. Your layout is kept.
- **Fuel:** a tank that is remembered, and paid refuelling at boat pumps.
- **Mod shop** at the pumps, including the name on the stern. Your look is kept.
- **Start screen:** choose where you begin, such as the yacht, a home or where you last slept. Off by default: turn it on under *Yacht* in the phone app. Also knows the camper of Immersive Camping.
- **Safer saves:** the position is kept under way, and a yacht that vanishes comes back for free.

## Pictures

| | |
| --- | --- |
| ![A swimwear party on the bow of the Dibnah](images/party-bow.jpg) | ![Guests dancing and sitting on the aft deck](images/party-aft-deck.jpg) |
| ![A party on every deck, seen from above with a low sun](images/party-sunset.jpg) | ![The Dibnah from the side, with guests aboard](images/party-side.jpg) |
| ![The three yachts at sunset](images/three-yachts.jpg) | ![The sterns at night, with the lights on](images/night.jpg) |
| ![The saloon with a bed at dusk, and the captain](images/bedroom.jpg) | ![The phone app: trip, aboard, throwing a party and buying a yacht](images/phone-app.png) |

The furniture in the pictures was placed with the interior editor.

## Requirements

- GTA VI story mode **1.0.2.1**
- **[VISE Luau](https://github.com/letilav0/VISE/releases)**
- Optional: **Homestead**, for your homes on the start screen
- Optional: **Immersive Camping**, which works alongside this mod

## Languages

The mod follows the language of the game: English, French, German, Italian, Spanish (Spain and Mexico), Portuguese (Brazil), Polish, Russian, Korean, Japanese and Chinese (simplified and traditional). In Korean, Japanese and Chinese the mod shop, interior editor and start screen stay English, because the script host has no letters for them.

The translations have not been checked by native speakers. Corrections are welcome: change a line in `scripts/lib/yl_words.luau`. New letters in the phone app need `tools/letters.py`.

## Install

1. **Back up your save** and close the game.
2. **Download** `leonida-yachts-1.1.0.zip` from the [latest release](https://github.com/Paradox101/leonida-yachts/releases/latest) and unpack it.
3. **Find your VISE folder.** That is the folder with `vise.log` in it.
   - Tequila Native: the `native` folder inside your game folder.
   - Other launchers: usually the folder of the program that starts the game.
   - No `vise.log` anywhere? Install [VISE](https://github.com/letilav0/VISE/releases) and start the game once.
4. **Copy the `scripts` and `plugins` folders** from the zip into your VISE folder. Merge the folders and replace files if Windows asks. The rest of the zip can stay where it is.
5. **Start story mode** and open **Leonida Yachts** on your phone.

It should look like this:

```
Your VISE folder
├─ vise.log
├─ plugins
│  ├─ slaapplek.asi
│  ├─ yacht-bed.asi
│  ├─ yacht-mirror.asi
│  └─ yacht-wardrobe.asi
└─ scripts
   ├─ yacht_life.luau
   ├─ slaapplek.luau
   ├─ jacht_inrichten.luau, jacht_modshop.luau, jacht_tanken.luau
   ├─ jacht_meubels, slaapplek_beelden, yacht_sounds
   └─ lib
      └─ files that start with yl_, jacht_ and slaapplek_
```

**Prefer a script?** If your VISE folder is called `native`, as on Tequila Native, `install.ps1` does step 4 for you and keeps a copy of the files it replaces. Open PowerShell in the unpacked folder and use your own game folder, the one that contains `native`:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -Game "C:\Path\To\Game"
```

**Update, or coming from Yacht Life: Extended?** Install it the same way, over the old files. You keep your yacht.

**Remove:** close the game and delete the files and folders shown above from `plugins` and `scripts`.

## Controls

| Action | Where |
| --- | --- |
| Hire the captain, choose a destination, bring the yacht | Phone > Leonida Yachts |
| Another captain, sell, other yachts | Phone > Leonida Yachts > *Yacht* |
| Talk to the captain | **E** near the captain; the prompt shows the button elsewhere |
| Move the yacht sideways | At the helm, nearly still: hold **1** or **LB** (port), **2** or **RB** (starboard). Steering keeps working |
| Edit the interior | Phone > Leonida Yachts > *Aboard* > *Edit interior* |
| Throw a party, switch or end it | Phone > Leonida Yachts > *Aboard* > *Throw a party* |
| Freshen up, use the mirror | CB69, at the washbasin: **E** and **X**, or follow the prompt |
| Light the fire table | CB69, next to it: **X**, or follow the prompt |
| TV on, next channel | Look at it, **F** or **Y** |
| TV off | Hold the same button |
| Refuel, mod shop | Moor at a boat pump and follow the prompt |

## Known limits

- Tested on one PC and one game version. Keep a backup of your save.
- The route planner, quay mooring, swim spots and cooking are new and have had little testing in the game.
- On the CB69 you sleep outside, on a day bed on the upper deck. It has no pillows, so the game's own bed scene does not play there: lie down and choose *Sleep until 07:00*.
- The mirror opens the barber menu of the game. Whether the game charges for it there has not been checked.
- A party asks a lot of the game. It ends by itself when you leave, go to sleep or start a mission.
- The CB69 can take damage while she only lies there. Why is not known yet, so the mod repairs her by herself. That also undoes damage you cause yourself.
- On the Yakuruna the bed takes the place of the starboard sofa.
- The wardrobe has only been tested together with Immersive Camping. Without it the mod uses its own way in, which has not been tried in the game.
- Only English has been seen in the game itself; the other languages were checked outside it.
- Reloading scripts while the game runs can cause a short hitch.

## Not working?

- **No Leonida Yachts on your phone?** Look in `vise.log` for lines with `[Leonida Yachts]`. You should see `1.1.0 loaded` and `phone ready`. If not, the files are in the wrong folder: compare with the overview under [Install](#install).
- **No bed scene, wardrobe, mirror or start screen?** These need the `.asi` files in the `plugins` folder of your VISE folder. Plugins only load when the game starts, so restart it.
- **The bed or wardrobe does nothing?** Let the yacht lie still first. Under way they are refused.
- **Two buttons for the same thing?** Remove Yacht Life and Yacht Life: Extended. This mod replaces both.
- **Found a bug or have an idea?** [Open an issue](https://github.com/Paradox101/leonida-yachts/issues/new/choose) and add the `[Leonida Yachts]` lines from the log.

## For developers

| Path | Contents |
| --- | --- |
| `scripts/yacht_life.luau` | Main script |
| `scripts/lib/yl_*` | Its modules |
| `scripts/jacht_*` | Interior editor, fuel and mod shop |
| `scripts/slaapplek*` | Start screen |
| `plugins/` | Plugins, with their source |
| `tools/` | Makes the pictures of the phone app and the furniture |
| `tests/` | Tests that run outside the game |

Some file names and comments are Dutch. Tests need [Luau](https://github.com/luau-lang/luau):

```
luau tests/kapitein.luau
python tests/yacht_life.py path/to/luau
```

Files ending in `_in_game.luau` are for use in the game.

## Credits

See [CREDITS.md](CREDITS.md).
