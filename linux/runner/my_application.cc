#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  GtkWindow* window;
  FlMethodChannel* links_channel;
  // Link magnet ou caminho de um .torrent ainda não buscado pelo Dart.
  gchar* pending_link;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// O aviso "linkAvailable" pode se perder se o Dart ainda estiver iniciando; por
// isso ele também chama "takeLink" assim que fica pronto.
static void links_method_call_cb(FlMethodChannel* channel,
                                 FlMethodCall* call,
                                 gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (strcmp(fl_method_call_get_name(call), "takeLink") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  g_autofree gchar* link = g_steal_pointer(&self->pending_link);
  g_autoptr(FlValue) value =
      link != nullptr ? fl_value_new_string(link) : fl_value_new_null();
  fl_method_call_respond_success(call, value, nullptr);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  if (self->window != nullptr) {
    // Antes do primeiro quadro a janela ainda não deve aparecer.
    if (gtk_widget_get_visible(GTK_WIDGET(self->window))) {
      gtk_window_present(self->window);
    }
    return;
  }

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;
  g_object_add_weak_pointer(G_OBJECT(window),
                            reinterpret_cast<gpointer*>(&self->window));
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "TorrentWave");

  // No Wayland o ícone vem do arquivo .desktop; isto cobre o X11.
  g_autofree gchar* executable = g_file_read_link("/proc/self/exe", nullptr);
  if (executable != nullptr) {
    g_autofree gchar* directory = g_path_get_dirname(executable);
    g_autofree gchar* icon =
        g_build_filename(directory, "data", "flutter_assets", "assets", "icon",
                         "torrentwave.png", nullptr);
    gtk_window_set_icon_from_file(window, icon, nullptr);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->links_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "torrentwave/links", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->links_channel, links_method_call_cb, self, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::command_line.
//
// Roda sempre na primeira instância: abrir o app de novo, ou por um link, só
// repassa os argumentos a ela. Duas instâncias gravariam o mesmo estado.
static int my_application_command_line(GApplication* application,
                                       GApplicationCommandLine* command_line) {
  MyApplication* self = MY_APPLICATION(application);
  int count = 0;
  g_auto(GStrv) arguments =
      g_application_command_line_get_arguments(command_line, &count);
  for (int i = 1; i < count; i++) {
    gchar* link = nullptr;
    if (g_ascii_strncasecmp(arguments[i], "magnet:", 7) == 0) {
      link = g_strdup(arguments[i]);
    } else if (arguments[i][0] != '-') {
      // Aceita file:// e caminhos relativos à pasta de quem chamou.
      g_autoptr(GFile) file = g_application_command_line_create_file_for_arg(
          command_line, arguments[i]);
      link = g_file_get_path(file);
    }
    if (link == nullptr) continue;
    g_free(self->pending_link);
    self->pending_link = link;
  }

  g_application_activate(application);
  if (self->pending_link != nullptr) {
    fl_method_channel_invoke_method(self->links_channel, "linkAvailable",
                                    nullptr, nullptr, nullptr, nullptr);
  }
  return 0;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_object(&self->links_channel);
  g_clear_pointer(&self->pending_link, g_free);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_HANDLES_COMMAND_LINE, nullptr));
}
