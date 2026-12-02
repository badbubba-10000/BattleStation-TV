// Native Linux foundation. GPLv3; see LICENSE and BSTV-NOTICE.md.
#include "linux_platform.h"
#include <cstring>
#include <cstdint>
#include <sys/statvfs.h>
#include <sys/vfs.h>

static void storage_call(FlMethodChannel*, FlMethodCall* call, gpointer) {
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  if (std::strcmp(method, "freeBytes") != 0 &&
      std::strcmp(method, "directoryInfo") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  if (fl_value_get_type(args) != FL_VALUE_TYPE_STRING) {
    fl_method_call_respond_error(call, "invalid_path", "Choose a local folder.", nullptr, nullptr);
    return;
  }
  const gchar* path = fl_value_get_string(args);
  struct statvfs fs;
  if (!g_path_is_absolute(path) || statvfs(path, &fs) != 0) {
    fl_method_call_respond_error(call, "storage_unavailable", "Unable to measure selected storage.", nullptr, nullptr);
    return;
  }
  // f_bavail measures space available to the current user, not root's reserve.
  const uint64_t available = static_cast<uint64_t>(fs.f_bavail) * fs.f_frsize;
  const int64_t bytes = available > INT64_MAX ? INT64_MAX : static_cast<int64_t>(available);
  if (std::strcmp(method, "freeBytes") == 0) {
    g_autoptr(FlValue) result = fl_value_new_int(bytes);
    fl_method_call_respond_success(call, result, nullptr);
    return;
  }
  g_autoptr(FlValue) result = fl_value_new_map();
  fl_value_set_string_take(result, "freeBytes", fl_value_new_int(bytes));
  struct statfs type;
  if (statfs(path, &type) == 0 && type.f_type == 0x4d44) {
    fl_value_set_string_take(result, "maxFileBytes", fl_value_new_int(4294967295LL));
  }
  fl_method_call_respond_success(call, result, nullptr);
}

static void desktop_call(FlMethodChannel*, FlMethodCall* call, gpointer window) {
  if (std::strcmp(fl_method_call_get_name(call), "setFullscreen") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  FlValue* args = fl_method_call_get_args(call);
  if (fl_value_get_type(args) != FL_VALUE_TYPE_BOOL) {
    fl_method_call_respond_error(call, "invalid_argument", "Expected fullscreen state.", nullptr, nullptr);
    return;
  }
  if (fl_value_get_bool(args)) gtk_window_fullscreen(GTK_WINDOW(window));
  else gtk_window_unfullscreen(GTK_WINDOW(window));
  fl_method_call_respond_success(call, nullptr, nullptr);
}

void register_linux_platform(FlBinaryMessenger* messenger, GtkWindow* window) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) storage = fl_method_channel_new(
      messenger, "tv.battlestation.bstv/storage", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(storage, storage_call, nullptr, nullptr);
  g_autoptr(FlMethodChannel) desktop = fl_method_channel_new(
      messenger, "tv.battlestation.bstv/linux", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(desktop, desktop_call,
      g_object_ref(window), g_object_unref);
}
