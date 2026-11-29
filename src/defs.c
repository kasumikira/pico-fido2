/*
 * Product definitions for combined Pico FIDO + Pico OpenPGP/PIV build.
 */

#include <string.h>
#include "picokeys.h"
#include "apdu.h"
#include "../pico-fido/src/fido/version.h"

uint8_t PICO_PRODUCT = 2; // Pico FIDO + OpenPGP
uint8_t PICO_VERSION_MAJOR = PICO_FIDO_VERSION_MAJOR;
uint8_t PICO_VERSION_MINOR = PICO_FIDO_VERSION_MINOR;

extern const uint8_t rescue_aid[];
extern int __real_register_app(int (*select_aid)(app_t *, uint8_t), const uint8_t *aid);

static int (*real_rescue_select)(app_t *, uint8_t) = NULL;
static int (*real_rescue_process_apdu)(void) = NULL;

static int guarded_rescue_process_apdu(void) {
    if (CLA(apdu) == 0x80 && INS(apdu) == 0x1D) {
        return SW_INS_NOT_SUPPORTED();
    }
    return real_rescue_process_apdu ? real_rescue_process_apdu() : SW_EXEC_ERROR();
}

static int guarded_rescue_select(app_t *a, uint8_t force) {
    int r = real_rescue_select(a, force);
    if (r == PICOKEYS_OK && a != NULL && a->process_apdu != NULL && a->process_apdu != guarded_rescue_process_apdu) {
        real_rescue_process_apdu = a->process_apdu;
        a->process_apdu = guarded_rescue_process_apdu;
    }
    return r;
}

int __wrap_register_app(int (*select_aid)(app_t *, uint8_t), const uint8_t *aid);
int __wrap_otp_enable_secure_boot(uint8_t bootkey, bool secure_lock);
int __wrap_otp_platform_enable_secure_boot(uint8_t bootkey, bool secure_lock);

int __wrap_register_app(int (*select_aid)(app_t *, uint8_t), const uint8_t *aid) {
    if (aid == rescue_aid ||
        (aid != NULL && aid[0] == rescue_aid[0] && memcmp(aid + 1, rescue_aid + 1, rescue_aid[0]) == 0)) {
        real_rescue_select = select_aid;
        return __real_register_app(guarded_rescue_select, aid);
    }
    return __real_register_app(select_aid, aid);
}

int __wrap_otp_enable_secure_boot(uint8_t bootkey, bool secure_lock) {
    (void)bootkey;
    (void)secure_lock;
    return PICOKEYS_EXEC_ERROR;
}

int __wrap_otp_platform_enable_secure_boot(uint8_t bootkey, bool secure_lock) {
    (void)bootkey;
    (void)secure_lock;
    return PICOKEYS_EXEC_ERROR;
}
