/*
 * Capture pipeline: grim + slurp, clipboard via wl-copy.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class Capture : Object {
		// time for the compositor to draw a frame without the popover / slurp's overlay
		private const uint SETTLE_MS = 80;
		// anything smaller than this both ways is a stray click or an empty capture
		private const int MIN_SIZE = 4;

		private Settings settings;
		private History history;

		public bool busy { get; private set; default = false; }
		public bool window_supported { get; private set; default = false; }
		public string window_unsupported_reason { get; private set; default = ""; }

		public signal void tick(int seconds_left);       // countdown during the delay
		public signal void shutter();                    // the picture was just taken
		public signal void taken(string path, bool copied);
		public signal void failed(string message);
		public signal void dialog_picked();              // it can't be captured by itself; select it instead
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

			string? geometry = null;
			if (mode == Mode.AREA) {
				geometry = yield select_area();
				if (geometry == null) return; // Escape
			} else if (mode == Mode.MONITOR && monitor_count() > 1) {
				geometry = yield select({ "slurp", "-o", "-r" });
				if (geometry == null) return;
			}

			int delay = settings.get_int("delay");
			for (int left = delay; left > 0; left--) {
				tick(left);
				yield Proc.sleep(1000);
			}
			if (delay == 0) yield Proc.sleep(SETTLE_MS);

			bool save = settings.get_boolean("save-to-disk");
			string path = next_filename(save);
			if (mode == Mode.WINDOW && window_id != null) {
				yield grim({ "-T", window_id }, path);
				if (is_empty(path)) {
					// labwc draws dialogs as part of their parent window, so a dialog
					// picked by itself comes out as a single pixel
					FileUtils.unlink(path);
					dialog_picked();
					geometry = yield select_area();
					if (geometry == null) return;
					yield Proc.sleep(SETTLE_MS);
					yield grim({ "-g", geometry }, path);
				}
			} else if (geometry != null) {
				yield grim({ "-g", geometry }, path);
			} else {
				yield grim({}, path);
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

		private async void grim(string[] what, string path) throws Error {
			// -l 1: the default compression takes about three times as long
			// on big screens and saves little
			string[] argv = { "grim", "-l", "1" };
			if (settings.get_boolean("include-pointer")) argv += "-c";
			foreach (var arg in what) argv += arg;
			argv += path;

			var result = yield Proc.run(argv);
			if (!result.ok) {
				throw new IOError.FAILED("%s", _("grim failed: %s").printf(
					result.errors != "" ? result.errors : result.output));
			}
		}

		/* A dragged rectangle. slurp reports a plain click as 1x1, so ask again until
		 * there's a real selection; null when cancelled. */
		private async string? select_area() throws Error {
			while (true) {
				string? geometry = yield select({ "slurp", "-d" });
				if (geometry == null) return null;
				int x, y, w, h;
				if (geometry.scanf("%d,%d %dx%d", out x, out y, out w, out h) != 4
						|| w >= MIN_SIZE || h >= MIN_SIZE) {
					return geometry;
				}
			}
		}

		private static bool is_empty(string path) {
			int w, h;
			return Gdk.Pixbuf.get_file_info(path, out w, out h) != null && w < MIN_SIZE && h < MIN_SIZE;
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
