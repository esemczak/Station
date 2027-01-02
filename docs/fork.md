<!-- summary: Why this fork is a widget on Omarchy's bar instead of a bar, what that removes, and how to bring Station's bar back. -->
<!-- code: manifest.json lib/panel/Tabs.js -->
# This fork is a widget, not a bar

Decided on 2027-01-02, and it overrides
[hosting the user's own bar](decisions.md#host-the-users-own-bar-instead-of-replacing-it).
Omarchy gives a replacement bar only a short list of its services, so widgets that need
another one lose features without an error (omacom/omarchy#21741: the Agents panel loses "Use a local model").
Hosting Omarchy's bar inside Station does not help, because Station is still the selected
bar. So the manifest no longer has the `bar` kind: Omarchy's own bar runs, with Station's
logo and indicator on it as one widget, and Station's service runs while that widget is a
saved row. Per-monitor bars and the Bar tab are gone with it.

A switch in Settings cannot offer both: Omarchy counts a plugin with the `bar` kind as
enabled only while it is the selected bar. The bar code and its tests stay, unused, so
upstream merges stay small. To bring the bar back, restore the `bar` kind and entry point
in `manifest.json` and remove `hidden` from the Bar tab in `lib/panel/Tabs.js`.
