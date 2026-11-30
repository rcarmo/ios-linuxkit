/* Local shim: this host has no execinfo.h and musl exports no backtrace().
   Stack unwinding is unavailable, so the crash dump prints nothing here. */
#ifndef _LOCAL_EXECINFO_H
#define _LOCAL_EXECINFO_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
static inline int backtrace(void **buffer, int size) { (void)buffer; (void)size; return 0; }
static inline void backtrace_symbols_fd(void *const *buffer, int size, int fd) {
    (void)buffer; (void)size; (void)fd;
}
#ifdef __cplusplus
}
#endif
#endif
