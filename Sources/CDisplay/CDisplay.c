// Private macOS APIs, kept in one place because an OS update may change them.
#include "CDisplay.h"
#include <IOKit/IOKitLib.h>
#include <dlfcn.h>
#include <unistd.h>

extern CFTypeRef IOAVServiceCreateWithService(CFAllocatorRef, io_service_t);
extern IOReturn IOAVServiceReadI2C(CFTypeRef, uint32_t chip, uint32_t offset, void *, uint32_t);
extern IOReturn IOAVServiceWriteI2C(CFTypeRef, uint32_t chip, uint32_t offset, void *, uint32_t);

enum { CHIP = 0x37, HOST = 0x51, LUMINANCE = 0x10 };

bool ab_apple_brightness(CGDirectDisplayID display, float *value) {
    static int (*get)(CGDirectDisplayID, float *);
    if (!get) {
        void *lib = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW);
        if (lib) get = (int (*)(CGDirectDisplayID, float *))dlsym(lib, "DisplayServicesGetBrightness");
    }
    return get && get(display, value) == 0;
}

static CFTypeRef service;

void ab_ddc_close(void) {
    if (service) CFRelease(service);
    service = NULL;
}

bool ab_ddc_open(void) {
    ab_ddc_close();
    io_iterator_t it;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &it)) return false;
    int found = 0;
    for (io_service_t s; (s = IOIteratorNext(it)); IOObjectRelease(s)) {
        CFTypeRef location = IORegistryEntryCreateCFProperty(s, CFSTR("Location"), NULL, 0);
        if (location && CFEqual(location, CFSTR("External")) && ++found == 1)
            service = IOAVServiceCreateWithService(NULL, s);
        if (location) CFRelease(location);
    }
    IOObjectRelease(it);
    if (found != 1) ab_ddc_close();
    return service != NULL;
}

bool ab_ddc_read_luminance(int *current, int *maximum) {
    if (!service) return false;
    for (int attempt = 0; attempt < 4; attempt++) {
        uint8_t q[4] = {0x82, 0x01, LUMINANCE};
        q[3] = 0x6E ^ HOST ^ q[0] ^ q[1] ^ q[2];
        uint8_t r[12] = {0};
        if (IOAVServiceWriteI2C(service, CHIP, HOST, q, sizeof q) == 0) {
            usleep(50000);
            if (IOAVServiceReadI2C(service, CHIP, HOST, r, sizeof r) == 0) {
                // Byte 1 is skipped: some displays garble it, but checksum it as 0x88.
                uint8_t sum = 0x50 ^ 0x6E ^ 0x88;
                for (int i = 2; i < 10; i++) sum ^= r[i];
                int max = r[6] << 8 | r[7];
                if (r[0] == 0x6E && r[2] == 0x02 && r[3] == 0 && r[4] == LUMINANCE && sum == r[10] && max > 0) {
                    *current = r[8] << 8 | r[9];
                    *maximum = max;
                    return true;
                }
            }
        }
        usleep(50000);
    }
    return false;
}

bool ab_ddc_write_luminance(int value) {
    if (!service) return false;
    uint8_t p[6] = {0x84, 0x03, LUMINANCE, (uint8_t)(value >> 8), (uint8_t)value};
    p[5] = 0x6E ^ HOST ^ p[0] ^ p[1] ^ p[2] ^ p[3] ^ p[4];
    bool ok = IOAVServiceWriteI2C(service, CHIP, HOST, p, sizeof p) == 0;
    usleep(50000);
    return ok;
}
