/*
 * Capture pipeline: grim + slurp, clipboard via wl-copy.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class Capture : Object {
		private Settings settings;
		private History history;

		public bool busy { get; private set; default = false; }
		public bool window_supported { get; private set; default = false; }
		public string window_unsupported_reason { get; private set; default = ""; }

		public signal void tick(int seconds_left);       // countdown during the delay
		public signal void shutter();                    // the picture was just taken
		public signal void taken(string path, bool copied);
		public signal void failed(string message);
		public signal void finished();                   // after taken / failed / cancelled

		public Capture(Settings settings, History history) {
			this.settings = settings;
			this.history = history;
			check_window_support.begin();
		}

		public async void run(Mode mode, string? window_id = null) {
			if (busy) return;
			busy = true;
			try {
				yield take(mode, window_id);
			} catch (Error e) {
				warning("Screenshot failed: %s", e.message);
				failed(e.message);
			}
			busy = false;
			finished();
		}

		private async void take(Mode mode, string? window_id) throws Error {
			Proc.require("grim");
			Proc.require("slurp");

			// let the popover finish hiding so it isn't in the picture
			yield Proc.sleep(250);

			string? geometry = null;
			if (mode == Mode.AREA || (mode == Mode.MONITOR && monitor_count() > 1)) {
				geometry = yield select(mode == Mode.MONITOR
					? new string[] { "slurp", "-o", "-r" }
					: new string[] { "slurp", "-d" });
				if (geometry == null) return; // Escape
			}

			int delay = settings.get_int("delay");
			for (int left = delay; left > 0; left--) {
				tick(left);
				yield Proc.sleep(1000);
			}
			if (delay == 0 && geometry != null) {
				yield Proc.sleep(150); // let slurp's overlay disappear
			}

			bool save = settings.get_boolean("save-to-disk");
			string path = next_filename(save);
			string[] argv = { "grim" };
			if (settings.get_boolean("include-pointer")) argv += "-c";
			if (mode == Mode.WINDOW && window_id != null) {
				argv += "-T";
				argv += window_id;
			} else if (geometry != null) {
				argv += "-g";
				argv += geometry;
			}
			argv += path;

			var grim = yield Proc.run(argv);
			if (!grim.ok) {
				throw new IOError.FAILED("%s", _("grim failed: %s").printf(grim.errors != "" ? grim.errors : grim.output));
			}
			shutter();

			bool copied = false;
			if (settings.get_boolean("copy-to-clipboard") || !save) {
				try {
					yield Proc.copy_png(path);
					copied = true;
				} catch (Error e) {
					warning("Clipboard: %s", e.message);
					if (!save) throw e; // nothing would be kept at all
				}
			}

			history.add(path);
			taken(path, copied);
		}

		/* slurp's geometry, or null when the selection was cancelled */
		private async string? select(string[] argv) throws Error {
			var slurp = yield Proc.run(argv);
			return (slurp.ok && slurp.output != "") ? slurp.output : null;
		}

		private int monitor_count() {
			var display = Gdk.Display.get_default();
			return display != null ? display.get_n_monitors() : 1;
		}

		private string next_filename(bool save) throws Error {
			string dir = save ? Files.save_dir(settings) : Files.temp_dir();
			Files.make_dir(dir, save ? 0755 : 0700);

			string? name = new DateTime.now_local().format(settings.get_string("filename-format"));
			if (name == null || name.strip() == "") name = _("Screenshot");
			return Files.unique_path(dir, name.replace("/", "-"));
		}

		/* Window capture needs grim >= 1.5 (-T) and compositor support (labwc has it) */
		private async void check_window_support() {
			try {
				Proc.require("grim");
				var help = yield Proc.run({ "grim", "-h" });
				if (!(help.output + help.errors).contains("-T")) {
					window_unsupported_reason = _("Your grim is too old for window capture (needs 1.5+)");
					return;
				}
				var check = yield Proc.run({ WINDOWS_HELPER, "--check" });
				if (!check.ok) {
					window_unsupported_reason = _("Your compositor doesn't support capturing single windows");
					return;
				}
				window_supported = true;
			} catch (Error e) {
				window_unsupported_reason = e.message;
			}
		}
	}
}
