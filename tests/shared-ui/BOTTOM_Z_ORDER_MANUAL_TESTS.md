# Bottom-module z-order — KDE Plasma manual acceptance

Run these checks after installing the build on a Plasma Wayland session. They are
required because the shared layer-shell surface, native input region, and blur
region cannot be fully validated by headless source tests.

1. Open Settings → Modules. Drag CAVA to the first row and Player below it. Place
them so their rectangles overlap. Confirm Player is drawn above CAVA. Reverse the
order and confirm CAVA is now above Player without moving either widget.
2. Save, close Settings, restart Quickshell, and verify the same order remains.
   Repeat with at least three overlapping modules to confirm there is no special
   case for the CAVA/Player pair.
3. Put an ordinary application window over the overlapping modules. Confirm the
   application still covers every Bottom module regardless of the selected order.
4. With two monitors connected, assign different modules to each monitor and
   place widgets near overlapping screen edges. Confirm every widget appears on
   its configured monitor, and changing the order does not move it to another
   monitor or cause input/blur regions to leak across outputs.
5. Test widgets with `manageInputMask` enabled and disabled, including Networks
   and Timer on the shared Bottom surface, plus Calendar in its dedicated Bottom-layer
   window. Click inside their controls, then click through transparent gaps. Confirm
   only intended module areas accept input.
6. Enable module blur independently on two overlapping modules with different
   radii. Confirm each blur follows its own visible widget, and disappears while
   that widget is hidden or animating out.
7. Enter layout editing and drag modules between corners and monitors. Confirm
   the complete Bottom surface temporarily enters edit mode, the edit outlines
   remain visible, and ordinary application windows behave as before after exit.
8. Open Calendar note editing and verify its dedicated window receives keyboard
   focus on the correct monitor. Close the editor and confirm that window releases
   keyboard focus again.
9. Verify Calendar, Timer options, Dashboard, Launcher, notifications, Settings,
   Networks, and Mopidy's top-panel reveal still open and close independently.
   These dedicated surfaces are intentionally not part of the ordinary Bottom
   ordering list.
10. Check slide/fade transitions, UI scaling, screen hotplug, and a Quickshell
    restart. Look for stale surfaces, duplicate widgets, flicker, or input dead
    zones.
