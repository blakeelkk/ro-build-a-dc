# UI style guide

Every screen in Build a Data Center follows this guide, today's and future ones. The look comes from the *Studly Pet – Animated Studs UI Pack* (BuiltByBit, resource 132280), studied from its nine gallery shots on 2026-12-22. We match its **style**; we don't copy its art. Every sprite and icon is our own, unless the owner buys the pack and its licence allows using its files.

**In one line:** chunky, bright and toylike. Dark navy panels with a coloured frame, slanted ribbons and buttons, big 3D icons that break out of their frames, and white rounded text with a dark outline.

Code: all UI is built from `src/Client/UI/Theme.luau` (the values below) and `src/Client/UI/UIKit.luau` (the parts below). Never set a colour, font, size or stroke by hand in a controller: add it to `Theme` if it's missing.

---

## 1. Principles

1. **Slant everything that's a label or action.** Title ribbons, buttons, tabs, currency bars, chips and the hotbar tray are parallelograms leaning right, about 10° (the top edge sits 4–6 px right of the bottom). Panels and cards stay square.
2. **Icons are big, 3D and break the frame.** A panel's icon sits half outside its title ribbon. A hotbar icon pokes above its tile. A currency icon overlaps its bar's left end.
3. **One accent colour per screen.** Each menu has its own colour (section 2.2), used for its title ribbon, frame, selected tab and hotbar tile. Nothing else on that screen uses it.
4. **Dark calm body, bright small parts.** Panel bodies are dark navy so the coloured buttons, cards and icons pop. Only actions and rewards are bright.
5. **Text is white, bold and outlined.** Every piece of text has a dark stroke, so it reads on any background.
6. **Studs are the texture.** Item cards and reward tiles carry a light stud grid (the "Studs" theme). Panel bodies carry faint diagonal stripes.
7. **Everything reacts.** Buttons squash when pressed, panels pop in, numbers tick up, and badges bounce. Motion is short (0.1–0.25 s) and never blocks input.

---

## 2. Colour

### 2.1 Base

| Token | Hex | Use |
| --- | --- | --- |
| `Navy` | `#1E2235` | Panel body |
| `NavyDeep` | `#151827` | Insets: progress tracks, empty slots, the hotbar tray |
| `NavyRow` | `#262B42` | Rows and cards inside a panel |
| `Line` | `#3A4160` | 1–2 px inner borders of rows and cards |
| `Ink` | `#141623` | Text stroke and outer outlines |
| `White` | `#FFFFFF` | Text, close X, slider knob |
| `Muted` | `#9AA3BF` | Secondary text (subtitles, "6/10", captions) |

### 2.2 Accents: one per screen

| Token | Hex | Used by |
| --- | --- | --- |
| `Red` | `#E5484D` | Shop |
| `Blue` | `#3FAAE8` | Inventory |
| `Gold` | `#F2B22E` | Build, rewards, offers |
| `Purple` | `#8A5CE6` | Racks (the rack panel) |
| `Pink` | `#EC4FA3` | Prestige/rebirth (later) |
| `Green` | `#6CC93E` | Daily, quests, success |
| `Steel` | `#5C6787` | Menu, settings, neutral |
| `Ice` | `#5CCBEF` | Cooling, on any screen (section 2.6) |
| `Volt` | `#FFC91F` | Power, on any screen (section 2.6) |

Every accent has a `Dark` partner, about 35% darker (for example `RedDark` `#A12E33`), used for its frame, the bevel under its buttons, and its stripes.

### 2.3 Buttons, by meaning (not by screen)

| Meaning | Colour | Examples |
| --- | --- | --- |
| Positive, buy, confirm | `Green` | Buy, Equip best, Claim, ON |
| Destructive, or leaving a mode | `Red` | Sell, Delete, Reset, Cancel, Done |
| Secondary | `Blue` | Take off, Take out, Turn, Lower, Raise |
| Special, premium, time-limited | `Gold` | Restock, Upgrade, Collect |
| Disabled, not yet | `Steel` at 60% | "Not yet", locked. Keep `Steel` off buttons that work beside others that may be disabled |
| Wood prices | `Wood` `#B07A43` | Any price paid in wood |

### 2.4 Rarity and tiers

Tile backgrounds for item cards (section 4.6). The Wood, Stone and Industrial building tiers reuse three of them.

| Rarity | Hex | Ours |
| --- | --- | --- |
| Common | `#D9DCE3` | tier 1, Wood |
| Uncommon | `#8ED65A` | tier 2 |
| Rare | `#4AB4F0` | tier 3, Stone |
| Epic | `#A673F0` | tier 4 |
| Legendary | `#F4B53A` | tier 5, Industrial |
| Mythical | `#F06BAA` | specials |

### 2.5 Progress fills

XP and level use `Blue`, quests and tasks `Green`, passes and tiers `Gold`, and resets `Pink`. Power uses `Volt` and heat against cooling uses `Ice`. Danger (power over cap, overheating) uses `Red`.

### 2.6 Skins: ice and electricity

Cooling is icy and power is electric everywhere. A part given the colour `Ice` or `Volt` also gets that skin from `Theme.Skin`:

| Skin | Pattern | Top edge | Where |
| --- | --- | --- | --- |
| `Ice` | snowflakes (`frost`) | hanging `icicles` | The Cooling tab, cooler cards and rows, every heat bar |
| `Volt` | lightning bolts (`bolts`) | an electric `arc` | The Power tab, generator cards, the HUD's power bar (a flash runs along it every few seconds) |

- **Tabs and bars** swap their stripes or dashes for the pattern and shade slightly towards the bottom. A bar's track is tinted too, so an empty bar still shows its skin.
- **Cards** swap their studs for the pattern and keep their exact tier colour.
- **Danger drops the skin:** a bar that turns `Red` is plain red until it recovers.

---

## 3. Type

| Token | Font | Size (px, at 1080p) | Use |
| --- | --- | --- | --- |
| `Title` | Fredoka One | 34 | Panel titles in their ribbon |
| `Heading` | Fredoka One | 22 | Big numbers, card names, section heads |
| `Body` | Fredoka One | 16 | Labels, buttons |
| `Small` | Fredoka One | 13 | Chips, captions, "x3 left", "Lv 25" |

- **One font:** `Enum.Font.FredokaOne` everywhere, with size alone setting the hierarchy. Gotham is retired.
- **Stroke:** every text gets a `UIStroke` (`Ink`, `ApplyStrokeMode.Contextual`): thickness 2 for `Title` and `Heading`, 1.5 for `Body`, 1 for `Small`.
- **Drop shadow on titles:** a copy of the label, offset (0, 3), in `Ink` at 40% transparency.
- **Numbers** use thousands separators (`572,831`) up to a million, then `1.2M`. The game's `Config.FormatNumber` already does this.
- **Case:** Sentence case for everything ("Equip best", "New stock in"). Titles are one or two words.

---

## 4. Parts

Sizes are at 1080p and scale with screen size (section 6). Corners are small: 6 px on panels and cards, and none on the slanted sprites.

### 4.1 Panel

- **Body:** `Navy` with faint diagonal stripes (the `Stripes` tile at 94% transparency). Corner 6 px.
- **Frame:** a 3 px border in the screen's accent `Dark` colour, plus a 1 px `Ink` outer line. A thin band of the accent's stripes runs along the top edge, 8 px tall.
- **Title ribbon:** a slanted ribbon in the accent colour, overlapping the panel's top-left corner, 56 px tall. The title is in `Title` type. The screen's icon (72–96 px) sits half outside the ribbon's left end.
- **Close button:** a slanted 44 × 44 square, `NavyDeep` with a white X and a 2 px white outline, overlapping the top-right corner.
- **Padding:** 16 px inside. Rows are spaced 8 px apart.
- **Size:** up to 720 × 480. On a phone, 92% of the screen width.
- **Opening:** the panel scales from 0.85 to 1 with `Back` easing over 0.2 s while its transparency fades in. The screen's hotbar tile rises and grows (section 4.8).

### 4.2 Button

- **Shape:** a slanted sprite tinted with its colour (section 2.3), with a 3 px bevel underneath in the colour's `Dark` and faint stripes over the top half. 44 px tall at least, because it's a tap target.
- **Text:** `Body` type, white with a stroke. A price button puts a 20 px currency icon to the left of the number.
- **States:**
  - Hover: 4% brighter and lifted 2 px.
  - Pressed: squashed to 0.95 for 0.08 s.
  - Disabled: `Steel` at 60%, with no hover.

### 4.3 Tab (side tabs in a panel)

A square tile, 96 × 72, tinted in its own colour with stripes. Its icon is centred and slightly overflowing, and a slanted label chip sits along the bottom edge. The selected tab gets a 2 px white outline and is 6% bigger.

### 4.4 Chip, badge and keybind

- **Chip:** a small slanted tag (`Small` type, 20 px tall) in the parent's colour or `NavyDeep`. Used for labels under icons, "x3 left", rarity names and level tags.
- **Badge:** a 26 px red circle (`#E83B3B`) with a 2 px white ring, holding a number or "!", pinned to an item's top-right corner. It bounces once when its number goes up.
- **Keybind:** a 22 px white square with a black letter, in the corner of the action it triggers (for example the "E" on the main action).

### 4.5 Progress bar

- **Track:** `NavyDeep`, 14–22 px tall, showing dashed segments where it isn't filled (the `Dashes` tile).
- **Fill:** a flat colour from section 2.5, with a lighter strip along its top third.
- **Text:** centred in `Small` type, stroked ("620 / 1,000 XP").
- **Changes** tween over 0.3 s.

### 4.6 Item card

- **Square tile:** background in its rarity colour (section 2.4), the `Studs` tile over it at 80% transparency, and a 2 px `Ink` outline.
- **Contents:** an icon centred at 70% of the tile.
  - Chips: a quantity chip top-right ("x3 left"), a rarity chip bottom-centre, and a level tag bottom-left ("Lv 25").
  - The name sits below the tile in `Heading` type.
  - The price button sits below the name.
- **States:** equipped or placed shows a green check top-left. Locked shows a dark overlay with a lock icon and "?". Selected gets a 2 px white outline and grows to 1.04.
- **Empty slot:** `NavyDeep` with a dashed `Line` border.

### 4.7 Currency bar (HUD)

A slanted `NavyDeep` bar, 40 px tall and 220 px wide. The currency icon (48 px) overlaps its left end. The amount is `Heading` type, right-aligned. A green slanted "+" square (32 px) sits at the right end when there's a way to get more. Numbers tick up over 0.3 s when they change.

### 4.8 Hotbar

- **Tray:** a slanted `NavyDeep` tray along the bottom centre, with a 2 px `Line` frame.
- **Tiles:** square 72 px tiles, each in its screen's accent with stripes. The icon (64 px) pokes 12 px above the tile. A slanted label chip sits along the bottom.
- **Open screen:** that screen's tile rises 12 px and grows to 1.15.
- **Tools:** a second tray beside the first, in place of Roblox's tool bar: a `Wood` tile per tool with its item icon, name and number key. The tool in hand rises like an open screen and gets a 3 px white edge. On phones the tiles are 48 px without names, and in portrait the tools go under the screens.
- **Badges** sit on a tile's corner (section 4.4).

### 4.9 Toggle and slider

- **Toggle:** a 64 × 30 slanted track. ON is `Green` with "ON" and the white knob on the right. OFF is `NavyDeep` with a muted "OFF" and the knob on the left. The knob moves over 0.12 s.
- **Slider:** a progress-bar track (section 4.5) in `Blue` with a white 18 × 26 knob. The value is shown at the right ("70%"). Pressing anywhere along it sets the value.

### 4.10 Row

A `NavyRow` rectangle with a 1 px `Line` border and a 6 px corner. A 40–56 px icon or tile sits on the left, a title (`Body`) and subtitle (`Small`, `Muted`) beside it, and actions on the right. Used for settings, quests, the rack panel's bays and refusal lists.

### 4.11 Toast, popup and banner

- **Toast:** a small panel (no ribbon) that slides up from the bottom centre, holds for 2.5 s, then fades. Refusals get a 4 px red left edge, and successes a green one.
- **Popup** (offline earnings, a confirm): a panel (section 4.1) in `Gold`, 360 px wide, with one big number in `Heading` type at 1.6× size and one primary button.
- **Banner** (tier-up, overheating): a slanted ribbon across the screen in the event's colour, with `Title` type and the icon breaking out. It slides in, holds, and slides out. Overheating stays while it lasts, in `Red`, pinned under the HUD. The tier-up uses the big size (`UIKit.banner(..., true)`): 120 px tall, a 150 px icon and `UIKit.sparkle` behind it; the icon and text shrink on screens under 700 px wide.
- **Selling always asks first:** a red popup with what you get back, a gold warning when the item comes out of a rack or off the plot, and Keep it / Sell. The rest of the screen is shaded and can't be pressed.
- **Strip:** a dark `NavyDeep` bar, 32 px tall, above a placement bar's buttons, saying what's in hand ("Open Frame Rack ×2").

### 4.12 Prompt card

What the player can do with the thing they stand at, in the bottom-left corner. A `Navy` panel 270 px wide with a 40 px ribbon in the thing's accent (racks `Purple`, the wood stand `Wood`), its item icon (68 px) breaking out on the left, and a 44 px button per action: `Green` for a press, `Blue` for a hold ("Hold to pick up"), with the key in a white square. Holding fills a white strip under the words. On touch there is no key and the button itself is tapped or held.

---

## 5. Icons

- **Style:** chunky, glossy 3D cartoon objects with a thick dark outline, bright saturated colours, and a highlight on the top-left. They're drawn on transparent backgrounds at 512 px and shown at 32–96 px.
- **Made with** the faceted stud skill (outlined toy finish) in Blender, rendered three-quarter from the front with a transparent background. That gives icons in the game's own studs style.
- **Composition:** one object per icon, filling about 85% of the square, tilted slightly. No text inside icons.
- **Set** (first pass): Cash, Wood, Power, Heat, Income, Rack, Server, Generator, Cooler, Axe, Shop, Inventory, Build, Settings, Floor, Wall, Roof, Upgrade, Lock, Check, Clock, Gift.
- **Item icons:** every shop item has its own, named by its item id, so a card shows the thing you buy; the set above is for tabs, menus and the HUD. Racks, servers, coolers, axes and walls are renders of the game's own models; generators and roof pieces are built with the kit. All come from `tools/ui/render_item_icons.py` (`assets/ui/icons/items/`). An item with no icon in `Theme.Icon` shows its category's.

---

## 6. Layout

- **HUD corners:**
  - Top-left: player card (later: level and XP).
  - Top-right: currency bars (Cash, Wood), stacked or side by side.
  - Left middle: quests and events (later).
  - Bottom centre: the hotbar (screens, then tools).
  - Bottom left: the prompt card, or the buttons while placing (`UIKit.bottomLeft`: above the thumbstick on touch, and above the hotbar where the two would meet).
  - Bottom right: the main action, big, gold and slanted, with its keybind, when the game has one (none yet: wood is sold at the stand).
- **Safe areas:** use `ScreenInsets.CoreUISafeInsets` for HUD ScreenGuis. Nothing sits under Roblox's top-left buttons.
- **Scaling:** `UIKit.scaled` puts a `UIScale` on every ScreenGui: scale = shortest screen side ÷ 1080, clamped to 1–1.2. It never shrinks below 1, so taps stay 44 points and text stays readable on phones; panels fit small screens through their scale sizes instead. Sizes in this guide are written at 1080p.
- **Short screens** (viewport under 600 tall, i.e. landscape phones): panels are 80% of the height and sit left of the HUD column, tabs drop to 52 tall, item cards drop to 96 px without their detail line (in 112 px cells, so prices fit), the hotbar tiles drop to 56 px and the hotbar hides while a panel is open or while building, and the HUD drops the wood's sale price.
- **Narrow screens** (under 1,220 px wide, where a 720 px panel can't clear the HUD column): panels start below the HUD instead of beside it, and tabs shrink to fit the bar.
- **The prompt card** hides while any panel is open.
- **Panels and the hotbar:** on tall screens a panel ends 8 px above the hotbar and grows upward (to its 720 × 480 cap); toasts sit just above the hotbar. The hotbar draws above panels.
- **Button labels** stay on one line: a long label shrinks (down to `Small`, 13) rather than wrapping. A long item name may shrink to 12. Card price buttons use short prices ("$12K", "$150K", "$1.50M").
- **Tap targets:** 44 px at least after scaling. The hotbar fits between the thumbstick and the jump button, and the main action sits above the jump button.
- **One panel at a time.** Opening one closes the others. Panels stack above the HUD (`DisplayOrder` 10), toasts above panels (20), and banners above everything (30).

---

## 7. Motion

| What | How |
| --- | --- |
| Panel open | Scale 0.85 → 1, `Back` out, 0.2 s; fade in 0.15 s |
| Panel close | Scale 1 → 0.9, `Quad` in, 0.12 s; fade out |
| Button press | Scale 0.95, 0.08 s, then back |
| Hover | Lift 2 px and brighten, 0.1 s |
| Badge appear or increase | Scale 0 → 1.2 → 1, 0.25 s |
| Number change | Tween the shown value over 0.3 s |
| Reward or tier-up | Banner slides in, 4 s hold, slides out; a sparkle burst behind the icon |

### 7.1 Sounds

`UIKit.play(name)` plays them in the Effects group, so the **Sound effects** slider covers them. Buttons, tabs, hotbar tiles, toggles and close buttons click by themselves.

| Name | When | Sound | Asset ID |
| --- | --- | --- | --- |
| `click` | Any working button | Roblox_UI_Small_Click, by Roblox | 15675032796 |
| `money` | Something was bought or sold | Cash Register 2, Pro Sound Effects | 9113728049 |
| `refuse` | Any refusal toast | Roblox_UI_Whistle_Low, by Roblox | 15675062723 |

All motion goes through `UIKit`, so a **Reduced motion** setting can switch it to fades only in one place once it's added to the Settings panel (later; it needs a saved setting).

---

## 8. Adding new UI: checklist

1. Pick the screen's accent from section 2.2. If none fits, add one to `Theme` with its `Dark` partner, and to this guide.
2. Build it only from `UIKit` parts: Panel, Popup, Button, Tab, Chip, Badge, Keybind, Bar, Card, CurrencyBar, Hotbar and tiles, Prompt card, Banner, Toggle, Slider, Row, Toast. `tools/ui/gallery.luau` shows them all in a playtest.
3. Give it an icon from the set (section 5). A new icon is made the same way and added to the list.
4. Check it at 1080p and on a phone, portrait and landscape: no text under 13 px after scaling, and every tap target at least 44 px. `tools/ui/sweep.luau` lists small buttons, small text, overlaps and off-screen pieces for each screen you open. The Device Simulator's touch phones don't take scripted clicks, so use custom desktop-form devices at phone sizes for clicking through.
5. Text is sentence case, one font, stroked.

---

## 9. Assets

Sprites, made by `tools/ui/make_sprites.py` and uploaded as Images on 2026-12-22 (the last four on 2026-12-23). All are white, tinted with `ImageColor3`. The slanted ones 9-slice horizontally only (the `SliceCenter` below), so their slanted ends stay whole.

| Sprite | Asset ID | Size | SliceCenter |
| --- | --- | --- | --- |
| slant_button | 100756883856163 | 128 × 64 | `Rect.new(14, 0, 114, 64)` |
| slant_ribbon | 125018076437542 | 256 × 64 | `Rect.new(14, 0, 242, 64)` |
| slant_bar | 117007812329714 | 256 × 48 | `Rect.new(11, 0, 245, 48)` |
| slant_chip | 87304246561923 | 64 × 24 | `Rect.new(7, 0, 57, 24)` |
| slant_square | 94956407159203 | 64 × 64 | `Rect.new(14, 0, 50, 64)` |
| stripes (tile) | 73827407978270 | 64 × 64 | — |
| studs (tile) | 106947325813018 | 64 × 64 | — |
| dashes (tile) | 88778218668233 | 32 × 16 | — |
| badge (red, not tinted) | 78061347409948 | 64 × 64 | — |
| frost (tile) | 132156592160020 | 64 × 64 | — |
| bolts (tile) | 98375370220761 | 64 × 64 | — |
| icicles (tiles sideways) | 94088832213709 | 64 × 16 | — |
| arc (tiles sideways) | 88090591855874 | 64 × 16 | — |

Icons, made with the faceted stud skill (`tools/blender/models/icons/*.py`), rendered by `tools/ui/render_icons.py` as 512 px transparent PNGs (`assets/ui/icons/`), and uploaded as Images on 2026-12-22 (cash and wood redrawn 2026-12-23):

| Icon | Asset ID | Icon | Asset ID |
| --- | --- | --- | --- |
| axe | 71757006410465 | income | 117725977851974 |
| build | 115451003515220 | inventory | 115813741250920 |
| cash | 102195319028571 | lock | 125985417930153 |
| check | 132716142895523 | power | 73482740081408 |
| clock | 114044212308237 | rack | 134199708261069 |
| cooler | 110917049368842 | roof | 132285407638387 |
| floor | 137836172610939 | server | 135324355260282 |
| generator | 126263820681030 | settings | 110202510288532 |
| gift | 131934805688329 | shop | 89183296926708 |
| heat | 71687481203116 | upgrade | 130606792661145 |
| wall | 95032315090753 | wood | 119272046178782 |

Item icons, by item id, rendered by `tools/ui/render_item_icons.py` (`assets/ui/icons/items/`) and uploaded as Images on 2026-12-22. `gen_diesel` has none and shows the generator icon:

| Item | Asset ID | Item | Asset ID |
| --- | --- | --- | --- |
| axe_hand | 133901304717358 | roof_stone_ridge | 113424670997311 |
| axe_steel | 77349691613695 | roof_stone_skylight | 135618766711432 |
| chainsaw | 114997901112351 | roof_stone_slope | 127098254563896 |
| cool_ac | 137772104096143 | roof_wood_eave | 84684430876904 |
| cool_fan | 71499184258821 | roof_wood_flat | 73859024808854 |
| cool_immersion | 134246169708876 | roof_wood_gable | 73200341456275 |
| cool_liquid | 73971553919821 | roof_wood_inner | 136795930100756 |
| cool_thermo | 101349699484192 | roof_wood_outer | 127515288497980 |
| gen_gas | 125826052812122 | roof_wood_ridge | 86867187277888 |
| gen_nuclear | 80253869376585 | roof_wood_skylight | 114711693903994 |
| gen_solar | 94270976770142 | roof_wood_slope | 107432274251733 |
| rack_dense | 70945639605760 | srv_ai | 118019774509053 |
| rack_frame | 115128175441995 | srv_basic | 104150616850184 |
| rack_quantum | 113869115594904 | srv_blade | 70983712183870 |
| rack_small | 89135567478909 | srv_gpu | 101401781868689 |
| rack_standard | 117421367343490 | srv_quantum | 136959773322752 |
| roof_industrial_eave | 111731007176814 | wall_industrial_doorway | 91888884182217 |
| roof_industrial_flat | 123801037567624 | wall_industrial_loading | 82292645343597 |
| roof_industrial_gable | 110403005837037 | wall_industrial_solid | 125979863633395 |
| roof_industrial_inner | 138619736343262 | wall_industrial_window | 108656410419979 |
| roof_industrial_outer | 128089123236077 | wall_stone_doorway | 78782159504764 |
| roof_industrial_ridge | 76416590320399 | wall_stone_loading | 108666503977168 |
| roof_industrial_skylight | 73583080750381 | wall_stone_solid | 134557834370923 |
| roof_industrial_slope | 128901151139826 | wall_stone_window | 82136627122795 |
| roof_stone_eave | 125756862506693 | wall_wood_doorway | 136027191083644 |
| roof_stone_flat | 112206261197782 | wall_wood_loading | 114605203769798 |
| roof_stone_gable | 105794989832448 | wall_wood_solid | 85786857196585 |
| roof_stone_inner | 121168072468598 | wall_wood_window | 125864897497175 |
| roof_stone_outer | 107577411263962 |  |  |
