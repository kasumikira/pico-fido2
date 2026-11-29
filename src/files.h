/*
 * Unified file IDs wrapper for combined Pico FIDO + Pico OpenPGP/PIV build.
 */

#ifndef _COMBINED_FILES_H_
#define _COMBINED_FILES_H_

#include "../pico-fido/src/fido/files.h"
#undef _FILES_H_
#undef EF_VAULT_KEY
#undef EF_DEV_CONF
#include "openpgp/files.h"

#endif // _COMBINED_FILES_H_
