#ifndef BSTV_LINUX_PLATFORM_H_
#define BSTV_LINUX_PLATFORM_H_
#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
void register_linux_platform(FlBinaryMessenger* messenger, GtkWindow* window);
#endif
