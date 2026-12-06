/* Memory, strings and windows for the Kotlin wrapper: the externs Native.kt declares by hand.
 *
 * Strings cross as real UTF-8. JNI's own GetStringUTFChars/NewStringUTF speak "modified
 * UTF-8" (NUL as two bytes, characters past U+FFFF as two three-byte surrogates), which the
 * library does not; so both directions go through UTF-16 here. */
#include "cadaclysm_jni_support.h"

#include <string.h>
#include <android/native_window_jni.h>

#define NATIVE(name) Java_studio_blitter_cadaclysm_Native_##name
#define PTR(p, off) ((char *)(intptr_t)(p) + (off))

char *cj_utf8(JNIEnv *env, jstring s) {
    if (!s) return NULL;
    jsize n = (*env)->GetStringLength(env, s);
    const jchar *u = (*env)->GetStringChars(env, s, NULL);
    if (!u) return NULL;
    char *out = (char *)malloc((size_t)n * 3 + 1);
    size_t o = 0;
    for (jsize i = 0; out && i < n; i++) {
        uint32_t c = u[i];
        if (c >= 0xD800 && c < 0xDC00 && i + 1 < n && u[i + 1] >= 0xDC00 && u[i + 1] < 0xE000) {
            c = 0x10000 + ((c - 0xD800) << 10) + (u[i + 1] - 0xDC00);
            i++;
        } else if (c >= 0xD800 && c < 0xE000) {
            c = 0xFFFD; /* a lone surrogate */
        }
        if (c < 0x80) {
            out[o++] = (char)c;
        } else if (c < 0x800) {
            out[o++] = (char)(0xC0 | (c >> 6));
            out[o++] = (char)(0x80 | (c & 0x3F));
        } else if (c < 0x10000) {
            out[o++] = (char)(0xE0 | (c >> 12));
            out[o++] = (char)(0x80 | ((c >> 6) & 0x3F));
            out[o++] = (char)(0x80 | (c & 0x3F));
        } else {
            out[o++] = (char)(0xF0 | (c >> 18));
            out[o++] = (char)(0x80 | ((c >> 12) & 0x3F));
            out[o++] = (char)(0x80 | ((c >> 6) & 0x3F));
            out[o++] = (char)(0x80 | (c & 0x3F));
        }
    }
    if (out) out[o] = 0;
    (*env)->ReleaseStringChars(env, s, u);
    return out;
}

void cj_free_utf8(char *s) { free(s); }

jstring cj_string(JNIEnv *env, const char *s) {
    if (!s) return NULL;
    size_t n = strlen(s);
    jchar *u = (jchar *)malloc((n + 1) * sizeof(jchar));
    if (!u) return NULL;
    size_t o = 0;
    const unsigned char *p = (const unsigned char *)s, *end = p + n;
    while (p < end) {
        uint32_t c = *p, need = 0;
        if (c < 0x80) need = 0;
        else if ((c & 0xE0) == 0xC0) { c &= 0x1F; need = 1; }
        else if ((c & 0xF0) == 0xE0) { c &= 0x0F; need = 2; }
        else if ((c & 0xF8) == 0xF0) { c &= 0x07; need = 3; }
        else { u[o++] = 0xFFFD; p++; continue; }
        p++;
        uint32_t k = 0;
        for (; k < need && p < end && (*p & 0xC0) == 0x80; k++, p++) c = (c << 6) | (*p & 0x3F);
        if (k < need || c > 0x10FFFF || (c >= 0xD800 && c < 0xE000)) { u[o++] = 0xFFFD; continue; }
        if (c >= 0x10000) {
            c -= 0x10000;
            u[o++] = (jchar)(0xD800 + (c >> 10));
            u[o++] = (jchar)(0xDC00 + (c & 0x3FF));
        } else {
            u[o++] = (jchar)c;
        }
    }
    jstring r = (*env)->NewString(env, u, (jsize)o);
    free(u);
    return r;
}

JNIEXPORT jlong JNICALL NATIVE(alloc)(JNIEnv *env, jclass c, jlong bytes) {
    (void)env; (void)c;
    return (jlong)(intptr_t)calloc(1, bytes > 0 ? (size_t)bytes : 1);
}
JNIEXPORT void JNICALL NATIVE(free)(JNIEnv *env, jclass c, jlong p) { (void)env; (void)c; free((void *)(intptr_t)p); }

#define GETPUT(Name, jtype, ctype) \
    JNIEXPORT jtype JNICALL NATIVE(get##Name)(JNIEnv *env, jclass c, jlong p, jlong off) { \
        (void)env; (void)c; ctype v; memcpy(&v, PTR(p, off), sizeof v); return (jtype)v; } \
    JNIEXPORT void JNICALL NATIVE(put##Name)(JNIEnv *env, jclass c, jlong p, jlong off, jtype v) { \
        (void)env; (void)c; ctype w = (ctype)v; memcpy(PTR(p, off), &w, sizeof w); }
GETPUT(Byte, jbyte, int8_t)
GETPUT(Int, jint, int32_t)
GETPUT(Long, jlong, int64_t)
GETPUT(Float, jfloat, float)
GETPUT(Double, jdouble, double)
GETPUT(Pointer, jlong, intptr_t)

JNIEXPORT jstring JNICALL NATIVE(string)(JNIEnv *env, jclass c, jlong p) {
    (void)c;
    return cj_string(env, (const char *)(intptr_t)p);
}
JNIEXPORT jlong JNICALL NATIVE(cString)(JNIEnv *env, jclass c, jstring s) {
    (void)c;
    return (jlong)(intptr_t)cj_utf8(env, s);
}
JNIEXPORT jobject JNICALL NATIVE(buffer)(JNIEnv *env, jclass c, jlong p, jlong bytes) {
    (void)c;
    if (!p) return NULL;
    return (*env)->NewDirectByteBuffer(env, (void *)(intptr_t)p, bytes);
}

#define ARRAYS(Name, Lower, jarr, jtype) \
    JNIEXPORT jarr JNICALL NATIVE(Lower##s)(JNIEnv *env, jclass c, jlong p, jint n) { \
        (void)c; jarr a = (*env)->New##Name##Array(env, n < 0 ? 0 : n); \
        if (a && p && n > 0) (*env)->Set##Name##ArrayRegion(env, a, 0, n, (const jtype *)(intptr_t)p); \
        return a; } \
    JNIEXPORT void JNICALL NATIVE(put##Name##s)(JNIEnv *env, jclass c, jlong p, jarr a) { \
        (void)c; if (!p || !a) return; \
        (*env)->Get##Name##ArrayRegion(env, a, 0, (*env)->GetArrayLength(env, a), (jtype *)(intptr_t)p); }
ARRAYS(Float, float, jfloatArray, jfloat)
ARRAYS(Double, double, jdoubleArray, jdouble)
ARRAYS(Int, int, jintArray, jint)
ARRAYS(Byte, byte, jbyteArray, jbyte)

JNIEXPORT jlong JNICALL NATIVE(windowOf)(JNIEnv *env, jclass c, jobject surface) {
    (void)c;
    return surface ? (jlong)(intptr_t)ANativeWindow_fromSurface(env, surface) : 0;
}
JNIEXPORT void JNICALL NATIVE(releaseWindow)(JNIEnv *env, jclass c, jlong w) {
    (void)env; (void)c;
    if (w) ANativeWindow_release((ANativeWindow *)(intptr_t)w);
}
