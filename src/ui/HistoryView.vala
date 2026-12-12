/*
 * "Recent screenshots": a collapsible list with per-shot buttons.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class HistoryView : Gtk.Box {
		private const ShotAction[] ROW_ACTIONS = {
			ShotAction.COPY, ShotAction.EDIT, ShotAction.SAVE, ShotAction.SHOW, ShotAction.DELETE
		};

		private Settings settings;
		private Shots shots;
		private Gtk.Expander expander;
		private Gtk.ListBox list;
		private Gtk.Button clear_button;

		public signal void problem(string message);
		public signal void done();   // something opened elsewhere; the popover can go

		public HistoryView(Settings settings, Shots shots) {
			Object(orientation: Gtk.Orientation.VERTICAL, spacing: 2);
			this.settings = settings;
			this.shots = shots;

			list = Widgets.list(_("Your screenshots will show up here"));
			list.row_activated.connect((row) => act(ShotAction.OPEN, ((HistoryRow) row).file));

			var folder_button = Widgets.text_button(_("Open folder"));
			folder_button.clicked.connect(open_folder);
			clear_button = Widgets.text_button(_("Clear history"));
			clear_button.clicked.connect(() => shots.history.clear());

			var buttons = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);
			buttons.homogeneous = true;
			buttons.pack_start(folder_button);
			buttons.pack_start(clear_button);

			var content = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
			content.margin_top = 6;
			content.pack_start(Widgets.scroller(list, 330), true, true, 0);
			content.pack_start(buttons, false, false, 0);

			expander = new Gtk.Expander("");
			expander.use_markup = true;
			expander.add(content);
			settings.bind("history-expanded", expander, "expanded", SettingsBindFlags.DEFAULT);

			pack_start(new Gtk.Separator(Gtk.Orientation.HORIZONTAL), false, false, 2);
			pack_start(expander, true, true, 0);

			show_all();
			no_show_all = true; // visibility comes from the setting only
			settings.bind("show-history", this, "visible", SettingsBindFlags.GET);

			shots.history.changed.connect(rebuild);
			shots.editors.changed.connect(rebuild);
			settings.changed["show-thumbnails"].connect(() => rebuild());
			rebuild();
		}

		private void rebuild() {
			list.foreach((child) => child.destroy());

			var items = shots.history.items();
			bool thumbnails = settings.get_boolean("show-thumbnails");
			foreach (var path in items) {
				ShotAction[] actions = {};
				foreach (var a in ROW_ACTIONS) {
					if (shots.can(a, path)) actions += a;
				}
				var row = new HistoryRow(path, thumbnails, actions);
				row.action.connect(act);
				list.add(row);
			}
			list.show_all();

			clear_button.sensitive = items.length > 0;
			string title = Markup.escape_text(_("Recent screenshots"));
			expander.label = items.length > 0
				? "<b>%s</b>  <small>(%d)</small>".printf(title, items.length)
				: "<b>%s</b>".printf(title);
		}

		private void act(ShotAction action, string path) {
			// these open another app, so get out of the way
			if (action == ShotAction.OPEN || action == ShotAction.EDIT || action == ShotAction.SHOW) done();
			shots.run.begin(action, path, (obj, res) => {
				try {
					shots.run.end(res);
				} catch (Error e) {
					problem(e.message);
				}
			});
		}

		private void open_folder() {
			done();
			string dir = Files.save_dir(settings);
			try {
				Files.make_dir(dir, 0755);
			} catch (Error e) {
				warning("%s", e.message);
			}
			Files.open(dir);
		}
	}

	public class HistoryRow : Gtk.ListBoxRow {
		private const int THUMB_W = 96;
		private const int THUMB_H = 54;

		public string file { get; construct; }

		public signal void action(ShotAction action, string path);

		public HistoryRow(string path, bool thumbnail, ShotAction[] actions) {
			Object(file: path);
			bool unsaved = Files.is_unsaved(path);

			var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);
			box.margin = 4;

			if (thumbnail) {
				var thumb = new Gtk.Image.from_icon_name("image-x-generic-symbolic", Gtk.IconSize.DND);
				thumb.set_size_request(THUMB_W, THUMB_H);
				load_thumbnail.begin(thumb);
				box.pack_start(thumb, false, false, 0);
			}

			var name = unsaved ? Widgets.dim(_("Clipboard only")) : new Gtk.Label(Path.get_basename(path));
			name.halign = Gtk.Align.START;
			name.ellipsize = unsaved ? Pango.EllipsizeMode.END : Pango.EllipsizeMode.MIDDLE;
			name.max_width_chars = 20;
			var when = Widgets.dim(describe_time());
			when.halign = Gtk.Align.START;

			var text = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
			text.valign = Gtk.Align.CENTER;
			text.pack_start(name, false, false, 0);
			text.pack_start(when, false, false, 0);
			box.pack_start(text, true, true, 0);

			var buttons = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 0);
			buttons.valign = Gtk.Align.CENTER;
			foreach (var a in actions) buttons.pack_start(button(a, unsaved), false, false, 0);
			box.pack_end(buttons, false, false, 0);

			add(box);
		}

		private Gtk.Button button(ShotAction a, bool unsaved) {
			var b = Widgets.icon_button(icon(a), a.label(unsaved));
			b.clicked.connect(() => action(a, file));
			return b;
		}

		private static string icon(ShotAction a) {
			switch (a) {
				case ShotAction.COPY: return "edit-copy-symbolic";
				case ShotAction.EDIT: return "document-edit-symbolic";
				case ShotAction.SAVE: return "document-save-symbolic";
				case ShotAction.SHOW: return "folder-open-symbolic";
				case ShotAction.DELETE: return "user-trash-symbolic";
				default: return "image-x-generic-symbolic";
			}
		}

		private async void load_thumbnail(Gtk.Image target) {
			try {
				var stream = yield File.new_for_path(file).read_async();
				target.set_from_pixbuf(yield new Gdk.Pixbuf.from_stream_at_scale_async(stream, THUMB_W, THUMB_H, true, null));
			} catch (Error e) {
				// keep the generic icon
			}
		}

		private string describe_time() {
			try {
				var info = File.new_for_path(file).query_info(FileAttribute.TIME_MODIFIED, FileQueryInfoFlags.NONE);
				var dt = info.get_modification_date_time();
				if (dt == null) return "";
				dt = dt.to_local();
				var now = new DateTime.now_local();
				if (dt.get_year() == now.get_year() && dt.get_day_of_year() == now.get_day_of_year()) {
					/* TRANSLATORS: strftime format, keep the % codes */
					return dt.format(_("Today %H:%M:%S"));
				}
				/* TRANSLATORS: strftime format, keep the % codes */
				return dt.format(_("%Y-%m-%d %H:%M"));
			} catch (Error e) {
				return "";
			}
		}
	}
}
