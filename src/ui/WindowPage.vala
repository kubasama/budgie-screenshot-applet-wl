/*
 * Popover page listing open windows for Window capture.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class WindowPage : Gtk.Box {
		private Gtk.ListBox list;
		private Gtk.Spinner spinner;
		private Widgets.Message message;

		public signal void back();
		public signal void picked(string window_id);

		public WindowPage() {
			Object(orientation: Gtk.Orientation.VERTICAL, spacing: 8);
			margin = 10;
			set_size_request(340, -1);

			var back_button = Widgets.icon_button("go-previous-symbolic", _("Back"));
			back_button.clicked.connect(() => back());
			spinner = new Gtk.Spinner();

			var header = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6);
			header.pack_start(back_button, false, false, 0);
			header.pack_start(Widgets.bold(_("Pick a window")), true, true, 0);
			header.pack_end(spinner, false, false, 0);

			message = new Widgets.Message();
			list = Widgets.list();
			list.row_activated.connect((row) => picked(row.get_data<string>("id")));

			pack_start(header, false, false, 0);
			pack_start(message, false, false, 0);
			pack_start(Widgets.scroller(list, 380), true, true, 0);
		}

		public void load() {
			list.foreach((child) => child.destroy());
			message.show_text("");
			spinner.start();

			WindowInfo.fetch.begin((obj, res) => {
				spinner.stop();
				try {
					var windows = WindowInfo.fetch.end(res);
					if (windows.length() == 0) message.show_text(_("No windows open"));
					foreach (var w in windows) list.add(row(w));
					list.show_all();
				} catch (Error e) {
					message.show_text(e.message);
				}
			});
		}

		private Gtk.ListBoxRow row(WindowInfo w) {
			var icon = new Gtk.Image.from_gicon(w.icon(), Gtk.IconSize.LARGE_TOOLBAR);
			icon.pixel_size = 24;
			var title = new Gtk.Label(w.display_title());
			title.halign = Gtk.Align.START;
			title.ellipsize = Pango.EllipsizeMode.END;
			title.max_width_chars = 34;

			var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 10);
			box.margin = 6;
			box.pack_start(icon, false, false, 0);
			box.pack_start(title, true, true, 0);

			var row = new Gtk.ListBoxRow();
			row.set_data<string>("id", w.id);
			row.add(box);
			return row;
		}
	}
}
