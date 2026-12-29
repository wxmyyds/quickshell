# Lock screen

Clavis offers the Default and Caelestia styles. The `theme.lockScreenStyle` preference accepts
`default` or `caelestia`; missing or invalid values select Default. A lock session keeps its
initial style. Both styles use the same session lock and PAM authentication.

The pre-lock image is a visual aid, not a prerequisite for locking. Capture must be isolated
from the main session, time-bounded and private. A failed capture must not prevent authentication
or leave the user waiting for an image. Default shows the wallpaper without a transition to a
missing snapshot. An old capture must never appear in a later session. Release temporary images
when the session ends or the request is cancelled.

For manual acceptance, use an explicitly authorized graphical test session. Check both styles,
multiple outputs, unavailable capture, repeated requests, input clearing, rejected passwords and
successful unlock. Normal development checks must not lock a live desktop.
