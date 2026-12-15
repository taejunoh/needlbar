# Needlbar brand

What the mark means, the rules for using it, and why it looks the way it does. How the icon files are
built and checked is in `docs/app-icon.md`.

## Position

For developers who work in AI coding tools, Needlbar is the quiet macOS menu-bar instrument that
shows how much AI quota is left, next to system vitals.

The mark should say **one reading, how much is left**. It should not say "system load", "chart" or
"AI".

| Trait | In the design | Rules out |
|---|---|---|
| Quiet | Few solid shapes, blue and neutrals | Gradients, added glow, many hues |
| Precise | One pivot, one arc, clean gaps | Hand-drawn or blobby forms |
| Trustworthy | Stable and centred | Drama, tilt, transparency tricks |
| Native | Standard macOS tile, system-drawn depth | Custom bevels or chrome |
| Calm about risk | The needle leaves plenty remaining | Red zones, warning stripes |

## The mark

Three parts on a cobalt tile:

- **Remaining:** the long paper-coloured arc on the left.
- **Used:** the short light-blue arc on the right.
- **Needle:** a tapered needle on a round hub, pointing at the gap between the two.

The reading is fixed at roughly 70% left. It is a symbol, not live data: never animate it or redraw it
to match the user's quota.

The **menu-bar glyph** is the same gauge in one colour, redrawn for 18 pt rather than scaled down. It
appears in the menu bar when no module is shown or nothing else fits, in the Settings preview, and in
the dashboard header. It is a template image, so macOS picks its colour.

## Colour

| Token | Value | Default icon | Dark icon |
|---|---|---|---|
| Cobalt | `#2347D9` | Tile | Used arc |
| Paper | `#F3F1EC` | Remaining arc, needle | Remaining arc |
| Light cobalt | `#7C97FF` | Used arc | Needle |
| Night | `#16203F` | none | Tile |

Contrast against the tile:

| | Default | Dark |
|---|---|---|
| Remaining arc | 6.25:1 | 14.17:1 |
| Needle | 6.25:1 | 5.89:1 |
| Used arc | 2.60:1 | 2.27:1 |

The used arc is deliberately secondary, and it is faint at a true 16 px. Never let it carry meaning
alone. In the tinted style the needle is white and the arcs are greys.

These are icon colours. They do not replace the app's status colours or system accent, and orange and
red stay reserved for warnings and errors.

## Rules

**Do**
- Use the app icon in full colour where the system shows an app, and the glyph inside the interface.
- Keep all three parts, the gaps between them and the needle angle.
- Check any change at 16, 18 and 32 px, on light and dark, before judging it large.

**Don't**
- Add ticks, numbers, a red zone or a full dial.
- Reduce the mark to a needle without its arc.
- Use sparkles, starbursts or rays, or any AI provider's shape or palette. Needlbar is neutral between
  providers.
- Go back to a generic bar chart. The old `chart.bar.fill` symbol is blocked by a source test.
- Add your own shadow, gloss or rounded tile. macOS supplies them.

## Why this design (decided 2026-12-14)

Ten concepts were drawn, then narrowed to three and retested as small icons with the name hidden. The
testers were AI models, not people, so treat the results as a guide.

| Option | Result |
|---|---|
| **D1, gauge on cobalt** | **Chosen.** Both testers read a gauge (confidence 3 and 4 of 5) and about 70% left. |
| D2, gauge on paper | Read equally well, but the tile disappears on white at 16 px. |
| A, split tile | The most distinctive, but read as a slash or road stripes. |
| B, slab and needle; C, needle on a bar | Read as a slash, a brush or a pen. |
| Monogram N | Memorable, but too close to Notion. |

The first idea was the literal name: a needle on a bar. Every version without an arc read as a slash, a
pen or a letter. The arc is what makes the line a needle, so it must stay.

## Known trade-offs

- Gauges are common among system monitors, so the mark is clear rather than unique.
- The icon alone does not say whether the long arc means left or used. The interface says it in words
  ("Quota remaining").
- The final menu-bar glyph was adjusted after the blind tests and was not retested.
- No trademark search has been done.
