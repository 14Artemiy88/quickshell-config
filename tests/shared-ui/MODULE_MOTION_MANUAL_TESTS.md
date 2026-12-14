# Module appearance and geometry motion — KDE manual checks

Run these checks in a real KDE Plasma / Wayland session. The shared module hosts
keep their surfaces mounted and animate the content with a short fade/scale;
configured width and height changes interpolate over a short size transition.
Position interpolation is intentionally not enabled yet.

## Enable / disable

1. Enable and disable several modules: Clock, CPU, Top Apps, Weather, Timer,
   Player, CAVA, Networks, Mopidy, and Calendar.
2. Verify the content fades/scales in and out smoothly without a compositor-owned
   window fade, flash, or surface recreation.
3. Disable a module while the pointer is over it. Verify it becomes click-through
   immediately, even while its visual exit transition is still finishing.
4. Toggle the same module rapidly on/off/on. Verify the transition reverses from
   its current progress and the module does not remain invisible or disabled.
5. Verify disabled modules stop view-only work through the `active` host flag;
   re-enabling restores the module without losing its persistent state.

## Geometry size

1. Open Settings → Modules → Layout editor and resize Clock, CPU, Top Apps, and
   Player using both width and height controls.
2. Verify the content layout, shared Bottom surface region, and blur/input region
   follow the interpolated size without clipping or a stale clickable rectangle.
3. Check adaptive-height modules separately: Timer, Volumes, and Networks.
4. Resize across the compact/regular/wide presentation breakpoints and verify
   the presentation mode changes cleanly without a jump or stale child layout.
5. Verify Settings and Mopidy dedicated windows preserve keyboard shortcuts,
   focus, and their independent visibility controls.

## Position — evaluation only

1. Move a module a short distance on the same monitor and observe the current
   immediate position update.
2. Move it between monitors with different resolutions/scales and verify the
   selected monitor and final local coordinates remain correct.
3. Confirm that drag-proxy preview remains attached to the pointer and that
   input/blur regions move with the final module geometry.

Do not treat the lack of position animation as a failure. Coordinate animation
will be considered separately after reviewing same-monitor and cross-monitor
behavior, because a monitor change also changes the owning Wayland surface.
