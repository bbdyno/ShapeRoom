# Legacy Liquid Fallback

`LegacyLiquidTabBar` is an iOS 18–25 navigation fallback, not a reconstruction of iOS 26 Liquid Glass.

The bar is one restrained capsule using `.thinMaterial`, a semantic border, and a low-intensity shadow. Selected items use brand tint plus a two-point underline, so selection is not communicated by color alone. Every item keeps a minimum 44pt hit target and a 24pt template icon.

When Reduce Transparency or Increased Contrast is enabled, Material is replaced by the opaque semantic fallback surface and the border becomes stronger. Reduce Motion removes the selection animation. The bar is hidden while the keyboard is presented and is inserted through the system safe area rather than hard-coded bottom padding.

The fallback must stay subordinate to feature content: no raised center action, per-tab capsules, glow, scale bounce, or character animation is permitted.
