<p align="center">
  <img src="assets/cover.png" alt="Kami Player Tweaks" width="720">
</p>

# Kami Player Tweaks: Grounded 2

Tune your character: stamina, movement speed, the time you stay downed, mutation slots and the chance of
gold creature cards. Choose a preset or set each value yourself.

> 🇧🇷 [Leia em português](#português)

## Options

| Option | Values | Game |
|---|---|---|
| Preset | Game values · Convenience · Custom | |
| Time to pick up your backpack (downed) | 30 – 900 s | 120 s |
| Stamina regeneration | 25 – 500 % | 100 % |
| Wait when exhausted | 0 – 200 % | 100 % |
| Walk / sprint / swim / fall speed | 50 – 300 % | 100 % |
| Steepest slope you can walk up | 45 – 85° | 60° |
| More equipped mutations | on / off, 1 – 99 slots | off |
| Gold card chance | 1 – 100 % | game's own chance |

**Convenience** preset: downed time 360 s, stamina regeneration 200 %, exhausted wait 50 %, walk 130 %,
sprint 125 %, swim and fall 120 %, slope 70°.

- Percentages multiply the game's own value. When the game changes a value by itself (a mutation, a status
  effect), the option is applied on top of the new value.
- Mutation slots are set when the game creates your character, before your save puts your equipped mutations
  back, so they stay equipped. Never fewer than the slots you already earned.
- Turning an option (or the whole mod) off puts the game's value back at once.

## Requirements

- Grounded 2 (Steam)
- [UE4SS for Grounded 2](https://www.nexusmods.com/grounded2/mods/259)
- Optional: [KamiHub](https://github.com/kamibiel/kami-hub) for the in-game menu (F6)

## Installation

Copy the `PlayerTweaks` folder into `...\Grounded2\Augusta\Binaries\Win64\ue4ss\Mods\`
(it already contains `enabled.txt`).

Change the options in the KamiHub menu (**F6**) or in `PlayerTweaks\config.ini` (applied within a second).

## Good to know

- Pure UE4SS Lua mod: no game files are replaced.
- Multiplayer: speed changes are corrected by the host for joining players; install it on both sides.
- Log: `...\Win64\ue4ss\UE4SS.log`, lines starting with `[PlayerTweaks]`. On the first load it writes the
  game's own values.
- Uninstall: delete the `ue4ss\Mods\PlayerTweaks` folder. Mutations above the game's limit may be unequipped
  by the game the next time you load.

## Credits

Replaces the author's use of [AIO Player Tweaks](https://www.nexusmods.com/grounded2/mods/13),
More Active Mutations and Easier Gold Cards (.pak mods). Independent code; no files from them are included.

## License

[MIT](LICENSE). Not affiliated with Obsidian Entertainment, Xbox Game Studios or Microsoft.

---

## Português

Ajuste o personagem: stamina, velocidade, tempo caído antes de morrer, espaços de mutação e chance de carta
dourada. Use uma predefinição (**Conveniência**) ou ajuste cada valor. Mude pelo menu do KamiHub (**F6**) ou
pelo `config.ini`. Instalação: copie a pasta `PlayerTweaks` para `...\Win64\ue4ss\Mods\`. Requer UE4SS for
Grounded 2.
