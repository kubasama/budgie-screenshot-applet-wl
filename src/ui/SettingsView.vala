/*
 * Shown in Budgie Desktop Settings -> Panel -> applet settings
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class SettingsView : Widgets.Form {
		public SettingsView(Settings settings) {
			base(settings);
			margin = 6;

			var folder = new Gtk.FileChooserButton(_("Screenshot folder"), Gtk.FileChooserAction.SELECT_FOLDER);
			folder.set_filename(Files.save_dir(settings));
			folder.file_set.connect(() => {
				var f = folder.get_filename();
				if (f != null) settings.set_string("save-path", f);
			});
			add_row(_("Save to"), folder);

			add_switch(_("Save screenshots to disk"), "save-to-disk");
			var copy = add_switch(_("Copy to clipboard"), "copy-to-clipboard", "wl-copy");
			// when not saving, copying is the whole point, so it's always on
			settings.bind("save-to-disk", copy, "sensitive", SettingsBindFlags.GET);

			var style = new Gtk.ComboBoxText();
			style.append("classic", _("Budgie Classic"));
			style.append("budgie", _("Budgie Screenshot"));
			settings.bind("icon-style", style, "active-id", SettingsBindFlags.DEFAULT);
			add_row(_("Button icons"), style);

			add_switch(_("Flash the screen on capture"), "flash");
			add_switch(_("Show notification"), "show-notification");
			add_switch(_("Show a face in the panel after a capture"), "show-emoji");
			add_switch(_("Show recent screenshots in the popover"), "show-history");
			add_switch(_("Shutter sound"), "play-sound", "canberra-gtk-play");
			add_switch(_("Re-open applet after capture"), "reopen-popover");
			add_switch(_("Show thumbnails"), "show-thumbnails");

			var size = new Gtk.SpinButton.with_range(0, 50, 1);
			settings.bind("history-size", size, "value", SettingsBindFlags.DEFAULT);
			add_row(_("History size"), size);

			var name = new Gtk.Entry();
			name.tooltip_text = _("strftime format, e.g. %Y-%m-%d_%H%M%S");
			settings.bind("filename-format", name, "text", SettingsBindFlags.DEFAULT);
			add_row(_("File name"), name);

			add_editor_rows(settings);
			show_all();
		}

		/* Editor dropdown (installed presets, None, Custom) + command for Custom */
		private void add_editor_rows(Settings settings) {
			string current = settings.get_string("editor");
			var picker = new Gtk.ComboBoxText();
			picker.append(Editors.NONE, _("None"));
			foreach (var p in Editors.PRESETS) {
				switch (Editors.installed(p)) {
					case EditorInstall.NATIVE:
						picker.append(p.id, p.name);
						break;
					case EditorInstall.FLATPAK:
						picker.append(p.id, "%s (Flatpak)".printf(p.name));
						break;
					default:
						// keep a chosen-but-uninstalled editor visible rather than silently switching
						if (p.id == current) picker.append(p.id, _("%s (not installed)").printf(p.name));
						break;
				}
			}
			picker.append(Editors.CUSTOM, _("Custom command"));
			settings.bind("editor", picker, "active-id", SettingsBindFlags.DEFAULT);
			add_row(_("Editor"), picker);

			var command = new Gtk.Entry();
			command.width_chars = 24;
			command.placeholder_text = "gradia %f";
			command.tooltip_text = _("%f file path, %u file URI, %d folder, %n file name, %% a literal %. Without %f or %u the path goes at the end.");
			settings.bind("editor-command", command, "text", SettingsBindFlags.DEFAULT);
			var label = add_row(_("Editor command"), command);

			label.no_show_all = command.no_show_all = true;
			picker.changed.connect(() => {
				label.visible = command.visible = picker.active_id == Editors.CUSTOM;
			});
			picker.changed();
		}
	}
}
