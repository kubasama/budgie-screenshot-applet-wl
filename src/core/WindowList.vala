/*
 * Open windows, as reported by the budgie-screenshot-wl-windows helper.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class WindowInfo : Object {
		public string id { get; construct; }
		public string app_id { get; construct; }
		public string title { get; construct; }

		public WindowInfo(string id, string app_id, string title) {
			Object(id: id, app_id: app_id, title: title);
		}

		public string display_title() {
			if (title != "") return title;
			if (app_id != "") return app_id;
			return _("Untitled window");
		}

		public Icon icon() {
			if (app_id == "") return new ThemedIcon("application-x-executable");
			foreach (var name in new string[] { app_id, app_id.down() }) {
				var info = new DesktopAppInfo(name + ".desktop");
				if (info != null && info.get_icon() != null) return info.get_icon();
			}
			// e.g. org.gnome.Nautilus -> nautilus, firefox -> firefox
			var parts = app_id.split(".");
			return new ThemedIcon.from_names({ app_id, app_id.down(), parts[parts.length - 1].down(),
				"application-x-executable" });
		}

		/* Sorted by title */
		public static async List<WindowInfo> fetch() throws Error {
			var helper = yield Proc.run({ WINDOWS_HELPER });
			if (!helper.ok) {
				throw new IOError.FAILED("%s", helper.errors != "" ? helper.errors : _("Could not list windows"));
			}

			var result = new List<WindowInfo>();
			foreach (var line in helper.output.split("\n")) {
				var f = line.split("\t", 3);
				if (f.length < 3 || f[0] == "") continue;
				result.append(new WindowInfo(f[0], f[1], f[2]));
			}
			result.sort((a, b) => strcmp(a.display_title().casefold(), b.display_title().casefold()));
			return result;
		}
	}
}
