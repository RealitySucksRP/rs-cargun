# RS Car Gun

By RealitySucksRP. Free, unencrypted full-source FiveM resource. No framework dependency.

## Features
- Launch selected in-game vehicles using supported firearms.
- Search dynamically discovered base-game, DLC and streamed add-on vehicle models.
- Categorized compact menu, favorites, random selection, launch speed, paint, spin and optional impact explosions.
- Configurable per-client vehicle cap and timed cleanup.

## Installation
1. Extract `rs-cargun` into your server resources directory.
2. Add `add_ace group.admin rs.cargun.admin allow` to server.cfg (or grant the ACE to your chosen principal).
3. Add `ensure rs-cargun` to server.cfg.
4. Join as an authorized player and press F9.

## Commands
| Command | Function |
| --- | --- |
| `/cargun` (F9) | Open or close selector |
| `/carguntoggle` | Arm or disarm |
| `/cargunmodel adder` | Select a model by spawn name |
| `/cargunclear` | Clear your launched vehicles |

## Customization
Edit config.lua for permissions, controls, speed limits, vehicle exclusions, cleanup and network settings. All Lua, HTML, CSS and JavaScript files are supplied unencrypted. No database or inventory integration is required.

## Permissions and deployment
ACE is enabled by default. Set Config.RequireAce to false only for trusted private environments. The permission check controls normal resource use; it is not an anti-cheat boundary. Vehicles are created client-side. Networked mode requires suitable server entity policies and should be tested with OneSync. Per-client limits are not global server limits. Use in controlled areas; launched vehicles can damage players and property in-game.

## Compatibility and verification
Designed for standalone operation alongside Qbox, QBCore and ESX, and for Legacy and Enhanced clients. Live compatibility, network ownership, cleanup, and model coverage must be verified on the target server before public deployment. No third-party vehicle assets are bundled.

## Distribution
Full source, no Asset Escrow configuration. Free distribution through the author's store does not itself grant redistribution rights. Contact the author for licensing questions.

### Category navigation
Hover over the category strip and use the mouse wheel, or click its left/right arrows. Focus a category and use the keyboard arrow keys, then Enter to select. The vehicle list retains normal vertical scrolling. Replace `html/rs-logo.webp` to customize the header logo.
