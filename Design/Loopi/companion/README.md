# Loopi companion prototype

Open `index.html` locally. Tap Loopi to greet it. Browse the wardrobe, select a thumbnail to preview it, and use **Equip** or **Cancel**. Drag the wardrobe handle or focus it and use the up and down arrow keys. The prototype keeps equipment in memory for the current session.

The original Loopi silhouette, ribbon and face coordinates drive the preview and thumbnails. The browser animates a single live character. Eyes blink on a varied timer. Greeting and item inspection have separate timed poses for the body, face, arm, foot and contact shadow. Background tabs, the pause control and Reduce Motion stop the acting.

## Rive handoff

`loopi-rig.svg` uses named vector layers, explicit fills and direct paths. Import into the Rive Editor and verify the ribbon clip and draw order against the approved SVG. Use a shared torso parent for the body, outline, ribbon clip and attachment groups so compression cannot separate the ribbon from the silhouette. Keep the contact shadow at stage level. Place independent eye controls at the existing eye centers, with feet and arms pivoted at their attachment points. Bring in the individual cosmetic shapes from the shared vector definitions in `../loopi-art.js`.

Author idle, blink, greet and inspect on separate tracks. Use data binding for palette colors and cosmetic visibility plus triggers for greet and item inspection. Blend reactions back into idle and export an authored `.riv` file. For an iOS integration pass, verify the exact Pact deployment target against the chosen package release and use the Apple Swift Concurrency APIs via Swift Package Manager. The prototype runs with SVG and browser animation.

- [Duolingo and Rive on layered character acting and natural transitions](https://www.rive.app/blog/duolingo-s-ai-powered-video-call-brings-lily-to-life)
- [Pokémon GO on petting and playing with a buddy](https://niantic.helpshift.com/hc/en/6-pokemon-go/faq/2149-what-is-quick-treat-mode/)
- [Rive character rigging and SVG import](https://rive.app/use-cases/character-animation)
- [Rive Apple runtime and current releases](https://github.com/rive-app/rive-ios/releases)
