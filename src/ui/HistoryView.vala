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
		private bool dirty = true;
		private uint generation = 0;  // bumped by every rebuild, stops older thumbnail loading
		private HashTable<string, Gdk.Pixbuf> thumbs = new HashTable<string, Gdk.Pixbuf>(str_hash, str_equal);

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

			shots.history.changed.connect(invalidate);
			shots.editors.changed.connect(invalidate);
			settings.changed["show-thumbnails"].connect(() => invalidate());
		}

		/* Bring the list up to date; call before showing the popover */
		public void refresh() {
			if (dirty) rebuild();
		}

		/* No point in rebuilding a list nobody sees, least of all right after a capture */
		private void invalidate() {
			dirty = true;
			if (get_mapped()) refresh();
		}

		private void rebuild() {
			dirty = false;
			generation++;
			list.foreach((child) => child.destroy());

			var items = shots.history.items();
			bool thumbnails = settings.get_boolean("show-thumbnails");
			HistoryRow[] rows = {};
			foreach (var path in items) {
				ShotAction[] actions = {};
				foreach (var a in ROW_ACTIONS) {
					if (shots.can(a, path)) actions += a;
				}
				var row = new HistoryRow(path, thumbnails, actions);
				row.action.connect(act);
				list.add(row);
				rows += row;
			}
			list.show_all();
			if (thumbnails) load_thumbnails.begin(rows);

			clear_button.sensitive = items.length > 0;
			string title = Markup.escape_text(_("Recent screenshots"));
			expander.label = items.length > 0
				? "<b>%s</b>  <small>(%d)</small>".printf(title, items.length)
				: "<b>%s</b>".printf(title);
		}

		/* One at a time, decoded off the main thread so the panel stays responsive */
		private async void load_thumbnails(owned HistoryRow[] rows) {
			uint mine = generation;
			var current = new HashTable<string, Gdk.Pixbuf>(str_hash, str_equal);
			foreach (var row in rows) {
				string key = row.thumbnail_key();
				Gdk.Pixbuf? pixbuf = thumbs.get(key);
				if (pixbuf == null) {
					pixbuf = yield decode(row.file);
					if (mine != generation) return;
				}
				if (pixbuf == null) continue; // keep the generic icon
				thumbs.insert(key, pixbuf);
				current.insert(key, pixbuf);
				row.set_thumbnail(pixbuf);
			}
			thumbs = current; // forget the ones no longer listed
		}

		private static async Gdk.Pixbuf? decode(string path) {
			Gdk.Pixbuf? result = null;
			SourceFunc resume = decode.callback;
			new Thread<void*>("thumbnail", () => {
				try {
					result = new Gdk.Pixbuf.from_file_at_scale(path, HistoryRow.THUMB_W, HistoryRow.THUMB_H, true);
				} catch (Error e) {
					// deleted or unreadable
				}
				Idle.add((owned) resume);
				return null;
			});
			yield;
			return result;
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
		public const int THUMB_W = 96;
		public const int THUMB_H = 54;

		private Gtk.Image? thumb = null;

		public string file { get; construct; }

		public signal void action(ShotAction action, string path);

		public HistoryRow(string path, bool thumbnail, ShotAction[] actions) {
			Object(file: path);
			bool unsaved = Files.is_unsaved(path);

			var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);
			box.margin = 4;

			if (thumbnail) {
				thumb = new Gtk.Image.from_icon_name("image-x-generic-symbolic", Gtk.IconSize.DND);
				thumb.set_size_request(THUMB_W, THUMB_H);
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

		public void set_thumbnail(Gdk.Pixbuf pixbuf) {
			if (thumb != null) thumb.set_from_pixbuf(pixbuf);
		}

		/* Changes when an editor saves over the file */
		public string thumbnail_key() {
			try {
				var info = File.new_for_path(file).query_info(
					FileAttribute.TIME_MODIFIED + "," + FileAttribute.STANDARD_SIZE, FileQueryInfoFlags.NONE);
				return "%s:%s:%s".printf(file, info.get_attribute_as_string(FileAttribute.TIME_MODIFIED),
					info.get_size().to_string());
			} catch (Error e) {
				return file;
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
