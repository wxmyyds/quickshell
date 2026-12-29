# CAVA spectrum core

This directory contains the unmodified `cavacore.c`, `cavacore.h` and `LICENSE` from
[karlstav/cava 1.0.0](https://github.com/karlstav/cava/tree/15f89867908fa66baaaec8d4b9a2d684a329a0fb).
Clavis builds only the spectrum engine into `Clavis.Cava`. Audio capture, rendering and
configuration remain with Clavis. FFTW comes from the system.

When updating the snapshot, review the C API and plan ownership, update the pinned revision
and preserve both MIT copyright notices in the [installed license](../../licenses/Cavacore-MIT.txt).
