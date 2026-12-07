#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>

/// Brightness (0...1) of an Apple display, as macOS itself reports it.
bool ab_apple_brightness(CGDirectDisplayID display, float *value);

/// Finds the external display's DDC/CI channel. Fails unless there is exactly one.
bool ab_ddc_open(void);
void ab_ddc_close(void);
bool ab_ddc_read_luminance(int *current, int *maximum);
bool ab_ddc_write_luminance(int value);
