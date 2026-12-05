# Roblox platform

For Roblox experiences: Roblox Studio place, Luau, `ScreenGui`-based UI, ViewportFrame models.
Adapted for **Hatch Dino** — a dinosaur incubator simulator/tycoon — but the rules hold for any
Roblox UI.

On Roblox, the player is a Roblox user on a phone, tablet, or desktop console, and the interface
is made of `Frame`s, not DOM nodes. The platform owns the viewport (the player's screen), the
camera, the input model, and the font set. Expression lives in color, silhouette, motion, and
content — never in re-inventing the platform's own idioms.

## The Roblox slop test

Would a Roblox player recognize this as a Roblox game? The tell is "ported from a website":
hover-dependent affordances, CSS-shaped flexbox thinking, fixed pixel layouts, a navigation model
with no back button, and text that shrinks to nothing on a phone. Roblox has its own idioms —
`Enum.SortOrder` grids, `ScrollingFrame` with explicit `AutomaticCanvasSize`, `UIListLayout` with
`FillDirection`, `UIScale` for responsive sizing — use them.

## Layout & structure

- **One `ScreenGui` root** (`ResetOnSpawn = false` for a persistent HUD). All UI lives under it.
- **`UIScale` is the responsive lever.** Roblox does not have CSS media queries. Scale the whole
  interface with `UIScale` based on viewport width rather than repositioning every element —
  Hatch Dino's `Core/Responsive` already computes this scale, and `Core/Selectors` feeds it.
- **Anchors, not offsets.** `AnchorPoint` + `UDim2` with scale for layout; `UDim2.fromOffset` only
  for fixed-size chrome (a badge, a stroke).
- **`ScrollingFrame` needs three things together:** `CanvasSize` = `UDim2.new(0, 0, 0, contentHeight)`,
  `AutomaticCanvasSize = Enum.AutomaticSize.Y`, and `ScrollBarThickness` set. Miss `AutomaticCanvasSize`
  and the list never scrolls; miss `CanvasSize` and content clips.
- **`UIListLayout` / `UIGridLayout` over hand-positioned children.** Set `SortOrder = LayoutOrder`
  and `FillDirection` explicitly; leave `FillDirection` at its default and a vertical list lands
  horizontal.
- **`UIAspectRatioConstraint`** for square cards (dino portraits, rarity tiles) so they don't
  stretch at wide aspect ratios.
- **Safe area.** `ScreenInsets`/`GuiService` safe-area values exist; on notched devices keep
  navigation clear of the bottom edge. Hatch Dino's `Spacing.Layer` reserves HUD/Screen/Modal/Toast
  z-order — respect it so toasts float above modals.

## Touch targets

- **Roblox's tap target is generous by default but small by design.** Hatch Dino's
  `Spacing.TouchMin = 60` (design pixels) is the floor; after the ~0.75 mobile scale that is
  ~45 real px. Never ship an interactive target below that.
- **Every `TextButton`/`ImageButton` needs `AutoButtonColor` handled deliberately** — the default
  press tint fights a custom palette.

## Typography

- **The Roblox font set is fixed:** `Enum.Font` only. `FredokaOne` for display/headings (rounded,
  cartoon, matches the dinosaur theme); `Gotham` family for body (`GothamMedium`, `GothamBold`).
  `Typography.Fonts` is the single source — don't hard-code `Enum.Font` in a screen.
- **`TextScaled` is a last resort.** It fights `AutomaticSize` and produces inconsistent type
  across a grid. Hatch Dino's `Typography.Sizes` are design pixels scaled by `Core/Responsive`.
- **Minimum readable size on mobile.** `Caption = 18` design px becomes ~13 real px on a phone —
  that is the floor, not the norm. Body is the default for anything the player must read.
- **`TextWrapped` plus `AutomaticSize` on `Y` is the standard combination** for paragraphs.

## Color & materials

- **`Color3` has no semantic tokens by default — build them.** `Colors.luau` is that layer:
  surfaces (`Panel`, `PanelAlt`, `PanelStroke`, `Track`), text (`Text`, `TextMuted`, `TextOnColor`),
  actions (`Primary`, `Secondary`, `Danger`, `Info`, `Disabled`), currencies (`Coins`, `Gems`,
  `Food`), and toast variants.
- **Contrast.** `Text = RGB(72,45,28)` on `Panel = RGB(255,244,218)` is high contrast;
  `TextMuted = RGB(140,108,84)` on the same panel is *not* — reserve it for secondary metadata,
  never for a price, a button label, or an error.
- **Rarity is the game's core color language.** `Shared/Visual/Rarity` is the single source for
  both UI and 3D model scale. `Rarity.Text()` already switches to white above rank 2 because
  Epic and Legendary backgrounds are too dark for dark text — don't override that per screen.
- **`UIGradient` for the world's light,** `UICorner` for shape, `UIStroke` for outline. Keep
  corner radii in `Spacing.Radius`; hand-rolled radii across screens read as sloppy.
- **No glassmorphism.** Roblox has no real blur; a semi-transparent `Frame` over a busy world is
  just mud. Use a solid `Panel` fill with a `PanelStroke`.

## Components & controls

- **Native idiom: `TextButton` with an `ImageButton` overlay for icon+label, `ScrollingFrame` for
  lists, `ViewportFrame` for live 3D previews.** Hatch Dino's `UI/Components` already wraps these
  (`Button`, `CurrencyPill`, `Modal`, `Panel`, `Toast`, `Window`, `Create`) — reuse them instead of
  hand-rolling a screen.
- **`ViewportFrame` needs `CurrentCamera` set** and a `WorldModel` child, or it renders nothing.
  Rotation is done by spinning the model, not the camera.
- **Modals must trap input.** A `Modal` that doesn't block the buttons behind it is the most
  common Roblox UI bug.
- **Toasts are transient and non-blocking.** They must never steal focus or sit over a tap target.

## Motion

- **`TweenService` with the project's duration tokens** (`Spacing.Duration`: Fast 0.12, Normal 0.2,
  Slow 0.35). Longer than 0.35s reads as lag in a game context.
- **Easing:** `Enum.EasingStyle.Quart` for entrances, `Quint`/`Back` for pops. Linear reads cheap.
- **`UIScale` for the "pop"** on a reward (0.9 → 1.05 → 1.0) rather than resizing frames —
  it keeps children anchored.
- **One animated element at a time per action.** A screen where everything moves is noise.
- **Camera shake and hit-stop belong to `Core/Tween`,** not to individual screens.

## Verifying the build

- **Screenshots come from Roblox Studio, never a browser.** Use the Roblox Studio MCP:
  `screen_capture` in Edit mode for layout, and `start_stop_play` + `screen_capture` during a
  playtest for the real runtime. `video_capture` for motion quality.
- **Verify by interacting, not by looking.** `user_mouse_input` and `user_keyboard_input` drive the
  actual UI; a screenshot of a screen you never opened proves nothing.
- **Check `get_console_output` after every Play** — UI errors in Roblox surface as console
  warnings, not as visual glitches.
- **Capture at least one phone aspect ratio.** Roblox's default Studio viewport is a wide
  desktop; the mobile scale (~0.75) is where layout breaks show up. Resize the Studio window or
  use the Device Simulator before declaring a layout good.
- **Screenshot the states, not just the screen.** Empty state, loading state, error state, and
  populated state are four different screens.

## What does not apply here

- The web `detect` CLI scans HTML/JSX/TSX — it has nothing to scan in a Luau project.
- `live` mode and the browser-based `shot`/`generate` verbs need a served web page. Roblox
  verification goes through the Studio MCP instead.
- The design-detector hook is tuned for web UI files. It is not installed in this project.
