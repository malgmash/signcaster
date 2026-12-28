# Asset credits

Every piece of art, sound, font or model that we did not make ourselves gets a row here.
Only add assets whose license allows use in a game. See CONTRIBUTING.md, "Assets".

| Asset | Author | License | Source link |
| --- | --- | --- | --- |
| Nunito variable font | The Nunito Project Authors | SIL Open Font License 1.1, bundled at `ui/fonts/nunito/OFL.txt` | [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/nunito) |
| Fredoka variable font | The Fredoka Project Authors | SIL Open Font License 1.1, bundled at `ui/fonts/fredoka/OFL.txt` | [Google Fonts source](https://github.com/google/fonts/tree/main/ofl/fredoka) |

The locker-room QB and football vectors come from the team's supplied sibling
`ui-concept/art.js`. Stadium geometry, store styling and the coin come from that prototype's
`style.css`. These are project artwork, with the overall project license still to be decided.

Godot adaptations split the QB into layers, convert its jersey numeral to paths, expand CSS
patterns into SVG geometry, and recolor layers for the existing catalog. Font files are
unmodified; their weights are selected through Godot FontVariation resources. Everything is
bundled locally. The game makes no requests to Google Fonts or other external services.
