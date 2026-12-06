/* The hand-written half of libcadaclysm_jni.so: what the generated glue (gen.py) leans on. */
#ifndef CADACLYSM_JNI_SUPPORT_H
#define CADACLYSM_JNI_SUPPORT_H

#include <jni.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

#include "cadaclysm.h"
#include "cadaclysm_blacksmith.h"
#include "cadaclysm_flavour.h"
#include "cadaclysm_view.h"

/* A String as NUL-terminated UTF-8 (real UTF-8, not JNI's modified UTF-8), from malloc;
 * NULL for a null String. Free with cj_free_utf8. */
char *cj_utf8(JNIEnv *env, jstring s);
void cj_free_utf8(char *s);

/* UTF-8 text as a String, copied; null for NULL. Invalid sequences become U+FFFD. */
jstring cj_string(JNIEnv *env, const char *s);

#endif
