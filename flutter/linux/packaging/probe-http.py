"""Observe libmpv log levels against an entirely synthetic loopback 401."""
import ctypes as c
import http.server
import threading
import time

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(401)
        self.send_header("Content-Length", "0")
        self.end_headers()
    def log_message(self, *args):
        pass

class Event(c.Structure):
    _fields_ = [("id", c.c_int), ("error", c.c_int), ("userdata", c.c_uint64), ("data", c.c_void_p)]
class Log(c.Structure):
    _fields_ = [("prefix", c.c_char_p), ("level", c.c_char_p), ("text", c.c_char_p), ("number", c.c_int)]

server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
mpv = c.CDLL("libmpv.so.2")
mpv.mpv_create.restype = c.c_void_p
for name in ["mpv_initialize", "mpv_terminate_destroy"]:
    getattr(mpv, name).argtypes = [c.c_void_p]
mpv.mpv_set_option_string.argtypes = [c.c_void_p, c.c_char_p, c.c_char_p]
mpv.mpv_request_log_messages.argtypes = [c.c_void_p, c.c_char_p]
mpv.mpv_command.argtypes = [c.c_void_p, c.POINTER(c.c_char_p)]
mpv.mpv_wait_event.argtypes = [c.c_void_p, c.c_double]
mpv.mpv_wait_event.restype = c.POINTER(Event)
handle = mpv.mpv_create()
assert handle
try:
    for k,v in [(b"vo",b"null"),(b"ao",b"null"),(b"terminal",b"no"),(b"ytdl",b"no"),(b"load-scripts",b"no"),(b"config",b"no")]:
        assert mpv.mpv_set_option_string(handle,k,v)>=0
    assert mpv.mpv_request_log_messages(handle,b"trace")>=0
    assert mpv.mpv_initialize(handle)>=0
    url = f"http://127.0.0.1:{server.server_port}/synthetic.ts".encode()
    assert mpv.mpv_command(handle,(c.c_char_p*3)(b"loadfile",url,None))>=0
    until=time.monotonic()+4
    while time.monotonic()<until:
        event=mpv.mpv_wait_event(handle,0.2).contents
        if event.id==2:
            log=c.cast(event.data,c.POINTER(Log)).contents
            text=log.text.decode(errors="replace").strip()
            if any(x in text.lower() for x in ["401","http","failed","error"]):
                print("NATIVE_HTTP_PROBE",log.prefix.decode(),log.level.decode(),text,flush=True)
finally:
    mpv.mpv_terminate_destroy(handle)
    server.shutdown()
