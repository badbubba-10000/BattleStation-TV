#!/usr/bin/env python3
"""Reproduce the R3 unchecked-null call in an isolated, core-disabled child."""
import ctypes
import locale
import resource
import subprocess
import sys

if len(sys.argv) > 1:
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    locale.setlocale(locale.LC_NUMERIC, 'en_US.UTF-8')
    mpv = ctypes.CDLL('libmpv.so.2')
    mpv.mpv_create.restype = ctypes.c_void_p
    mpv.mpv_set_option_string.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]
    ctx = mpv.mpv_create()
    assert ctx is None, 'Expected libmpv 0.37 to reject the non-C numeric locale'
    print('BASELINE_NULL_HANDLE_CONFIRMED', flush=True)
    mpv.mpv_set_option_string(ctx, b'vid', b'no')
    raise SystemExit('Expected the R3 unsafe call to SIGSEGV')

child = subprocess.run([sys.executable, __file__, '--unsafe-baseline'], capture_output=True, text=True)
assert child.returncode == -11 and 'BASELINE_NULL_HANDLE_CONFIRMED' in child.stdout, (child.returncode, child.stderr)
print('PASS: isolated R3 initialization sequence reproduced SIGSEGV after null mpv_create in a GTK-style locale.')
locale.setlocale(locale.LC_NUMERIC, 'C')
mpv = ctypes.CDLL('libmpv.so.2')
mpv.mpv_create.restype = ctypes.c_void_p
mpv.mpv_destroy.argtypes = [ctypes.c_void_p]
ctx = mpv.mpv_create()
assert ctx, 'C numeric locale must permit native handle creation'
mpv.mpv_destroy(ctx)
print('PASS: C numeric locale creates a valid native handle without changing the playback engine.')
