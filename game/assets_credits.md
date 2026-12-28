# Asset credits

Every piece of art, sound, font or model that we did not make ourselves gets a row here.
Only add assets whose license allows use in a game. See CONTRIBUTING.md, "Assets".

| Asset | Author | License | Source link |
| --- | --- | --- | --- |
| Nunito variable font | The Nunito Project Authors | SIL Open Font License 1.1, bundled at `ui/fonts/nunito/OFL.txt` | [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/nunito) |
| Fredoka variable font | The Fredoka Project Authors | SIL Open Font License 1.1, bundled at `ui/fonts/fredoka/OFL.txt` | [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/fredoka) |
| Bebas Neue font | Dharma Type | SIL Open Font License 1.1, bundled at `ui/fonts/bebas_neue/OFL.txt` | [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/bebasneue) |

The locker-room QB and football vectors come from the team's supplied sibling
`ui-concept/art.js`. Stadium geometry, store styling and the coin come from that prototype's
`style.css`. These are project artwork, with the overall project license still to be decided.

The title and mode-selection character layers, tree vectors and wand are exported from the
same prototype's `art.js` and `cursor.js` into `skins/menu/art/`. Its CSS supplies the layout,
colors, backdrop motion, title keyframes and mode-card animations. The exported motion tracks
live in `skins/menu/menu_motion.gd`; they animate decoration only. The original sibling
prototype is unchanged. No sign handshapes or sign demonstrations are added.

The QB field reuses those character and stadium assets. Its separate throwing arm, retro
arm, defender numerals and play diagram come from the same supplied artwork. The huddle card
and striped sign-art placeholder frames reproduce the prototype CSS. These frames contain
no handshape or sign illustration. Gameplay uses the same locally bundled fonts.

Wizard gameplay reuses the prototype's forest, wizard, hat, wand-tip and monster layers.
The open spellbook pages, purple thought bubble and Fredoka typography follow its CSS.
Galaxy robe, Moon hat and Crystal wand use the prototype's matching look values. The blue
buddy is its `petFluff` artwork, explicitly labeled as a placeholder for the catalog's pending
baby dragon. Starter and Sparkle boots use simple project-made placeholder shapes, also
labeled in the shop. Spell colors follow the existing catalog, with the prototype's rainbow
palette. The crystal menu cursor recolors the supplied wand. Spell sparks use a simple
project-made star shape. The existing striped placeholder cards
contain no ASL art. All animation timing is decorative; the engine controls live progression.

Godot adaptations split characters into layers, convert jersey numerals to paths, expand CSS
patterns into SVG geometry, and recolor layers for the existing catalog. Font files are
unmodified; their weights are selected through Godot FontVariation resources. Everything is
bundled locally. The game makes no requests to Google Fonts or other external services.
