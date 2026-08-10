# Tab Icon Generation Brief

## Art direction

The four icons use one bold, rounded, monochrome route language. They share a square optical box, generous padding, solid template rendering, and no background, text, shadow, gradient, or borrowed system symbol geometry.

## Generated assets

| Asset | Concept | Catalog path |
| --- | --- | --- |
| `tab_create` | Continuous route loop with a small endpoint spark | `App/Resources/Assets.xcassets/tab_create.imageset` |
| `tab_rooms` | Three route fragments surrounding shared negative space | `App/Resources/Assets.xcassets/tab_rooms.imageset` |
| `tab_results` | Completed asymmetric route loop with a finish notch | `App/Resources/Assets.xcassets/tab_results.imageset` |
| `tab_me` | Personal seal/face contour containing a route stroke | `App/Resources/Assets.xcassets/tab_me.imageset` |

## Generation method

The built-in image generation workflow produced one source per icon on a flat green chroma background. The project image helper removed the background and produced alpha PNGs. Each catalog contains 28pt, 56px, and 84px template variants for 1x, 2x, and 3x rendering.

The final prompts specified: original vector-friendly mobile glyph; pure black bold monoline subject; centered square composition; consistent optical weight; flat `#00ff00` removable background; no text, watermark, shadow, gradient, texture, reflection, standard person glyph, chart, trophy, house, chat bubble, or SF Symbols reproduction.
