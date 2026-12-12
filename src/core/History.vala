/*
 * The list of recent screenshots (stored in the "history" setting, newest first).
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class History : Object {
		private const string KEY = "history";
		private Settings settings;

		public signal void changed();

		public History(Settings settings) {
			this.settings = settings;
			settings.changed[KEY].connect(() => changed());
		}

		/* Paths that still exist, newest first */
		public string[] items() {
			string[] list = {};
			foreach (var p in settings.get_strv(KEY)) {
				if (FileUtils.test(p, FileTest.EXISTS)) list += p;
			}
			return list;
		}

		public void add(string path) {
			int max = settings.get_int("history-size");
			string[] keep = {};
			if (max > 0) keep += path;

			foreach (var p in items()) {
				if (p == path) continue;
				if (keep.length < max) {
					keep += p;
				} else if (Files.is_unsaved(p)) {
					FileUtils.unlink(p); // dropped off the list; nobody can reach it anymore
				}
			}
			// with history off, an unsaved shot still has to live until it's pasted
			if (max == 0 && Files.is_unsaved(path)) keep += path;
			settings.set_strv(KEY, keep);
		}

		public void rename(string from, string to) {
			rewrite(from, to);
		}

		public void remove(string path) {
			rewrite(path, null);
		}

		/* Forget everything; unsaved shots are deleted since nothing points at them anymore */
		public void clear() {
			foreach (var p in settings.get_strv(KEY)) {
				if (Files.is_unsaved(p)) FileUtils.unlink(p);
			}
			settings.set_strv(KEY, {});
		}

		/* Replace `target` with `replacement`, or drop it when that's null */
		private void rewrite(string target, string? replacement) {
			string[] list = {};
			foreach (var p in settings.get_strv(KEY)) {
				if (p != target) {
					list += p;
				} else if (replacement != null) {
					list += replacement;
				}
			}
			settings.set_strv(KEY, list);
		}
	}
}
