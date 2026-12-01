# Loopi prototype

Open `index.html` directly in a browser. The preview works offline. The left panel renders inline SVG. The right panel shows the original comparison sheet, which opens at full size through **Full sheet**.

Use the controls to compare colors, expressions, accessories and motions. **Subtle smile** also works independently of the selected eyes. **Reset design** restores the still, neutral ivory character. Motion starts only when selected.

## Vector files

`loopi.svg` is the neutral artwork. `loopi-smile.svg` enables its mouth. Both can be opened independently. The inline preview uses the same geometry so local file viewing requires no fetch requests. When editing the base silhouette, update both exports and the inline SVG.

All three use the same coordinate system as the supplied sheet. The neutral figure is traced from its large upper-left view. The prototype uses a flat outline and a light ivory wash.

| Layer | Purpose |
|---|---|
| ground-shadow | Elliptical contact shadow, outside the moving figure |
| rear-arm | Dark silhouette behind the left side of the body |
| left-foot, right-foot | Independent feet for the stepping cycle |
| body | Ivory fill using the shared shell path |
| ribbon | Filled S-shaped curve clipped to the shell |
| body-outline | Stroke following the same shell |
| left-eye, right-eye | Replaceable expressions at fixed eye centers |
| mouth | Optional smile, hidden in the neutral export |
| front-arm | Concealed at rest and raised for gestures |
| accessories | Removable vector artwork drawn above the character |

Pact and this preview share `loopi-art.js` for palettes, expressions and accessories and `loopi-motion.css` for animation. Pact bundles those resources and `loopi.svg` for offline use. The standalone controls live in `loopi.js` and `styles.css`. The reference PNG appears only in the comparison panel.
