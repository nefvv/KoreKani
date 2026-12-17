# Design ideas (2026-12-17)

Five directions for a less plain look, as static phone mockups (Home, a question, a right answer).
The owner picks the new default; the others can become choices in Settings.

- Canvas (private, owner only): https://claude.ai/artifact/KP1ty2UnRmV8hJKtBwinGQ
- Sources: `project/*.dc.html` (one artboard per idea, rendered by the canvas; not viewable on their
  own), layout in `project/canvas.json`.

| # | Idea | Feel | Colours | Type (mockup → app) |
|---|---|---|---|---|
| 1 | **Garten** | friendly, calm, motivating; the stage names become the look | cream #F4F1E6, forest #23633F, sun #F2C14E, blossom #D9668A | Nunito → SF Rounded (system); Hangul Jua (bundled) or system |
| 2 | **Hanji** (paper & ink) | calm, cultural, focused; a red seal stamp for a right answer | paper #F5EFE3, ink #1E1B18, vermilion #B23A26, jade #2F6F62 | Gowun Batang (bundled serif, Hangul + Latin) |
| 3 | **Seoul bei Nacht** | energetic, dark, neon signs | night #0D0B1E, magenta #FF4FA3, cyan #34E0E8, yellow #FFE45E | Space Grotesk → system; Hangul Do Hyeon (bundled) |
| 4 | **Pop** | playful, game-like; outlines and hard shadows | cream #FFF8EC, ink #1B1B1F, coral #FF6B57, sun #FFC93C, sky #5AB0FF, mint #46D39A | Rubik → system bold; Hangul Black Han Sans (bundled) |
| 5 | **Taegeuk** | clear, bold, editorial; flag red and blue | white, ink #111111, red #CD2E3A, blue #0047A0 | Inter → SF (system); Hangul Noto Sans KR Black → system heavy |

All fonts named are on Google Fonts under the SIL Open Font License, so they may be bundled.

## How switching designs in Settings would work

- A `Theme` value (colours, card style, corner radius, button style, font choices) in the SwiftUI
  environment, read by `DesignSystem/` (`Card`, button styles, `StageStyle`, `FacetStyle`,
  `WordCard`, `KoreanText`). Feature views keep using those components, so a theme is mostly a
  change in `DesignSystem/`, not in every screen.
- Settings gets a "Design" picker with a small preview per theme; the choice is stored in
  `AppSettings`. Default: the owner's pick. Every theme needs a dark-mode variant (Seoul bei Nacht
  is dark by nature and would get a light variant or stay dark).
- System parts (tab bar, navigation bars, keyboard) stay iOS-styled and only take the theme's tint.

Status: waiting for the owner's choice.
