/*
 * Actions on a taken screenshot, shared by the popover and the notification.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class Shots : Object {
		public Settings settings { get; construct; }
		public History history { get; construct; }
		public Editors editors { get; construct; }

		public Shots(Settings settings) {
			Object(settings: settings, history: new History(settings), editors: new Editors(settings));
		}

		public bool can(ShotAction action, string path) {
			switch (action) {
				case ShotAction.EDIT: return editors.argv(path) != null;
				case ShotAction.SAVE: return Files.is_unsaved(path);
				case ShotAction.SHOW: return !Files.is_unsaved(path);
				default: return true;
			}
		}

		public async void run(ShotAction action, string path) throws Error {
			switch (action) {
				case ShotAction.OPEN:
					Files.open(path);
					break;
				case ShotAction.COPY:
					yield Proc.copy_png(path);
					break;
				case ShotAction.EDIT:
					var argv = editors.argv(path);
					if (argv != null) Proc.spawn(argv);
					break;
				case ShotAction.SAVE:
					save(path);
					break;
				case ShotAction.SHOW:
					Files.show_in_folder(path);
					break;
				case ShotAction.DELETE:
					remove(path);
					break;
			}
		}

		/* Move an unsaved shot into the screenshots folder; returns the new path */
		public string save(string path) throws Error {
			string dir = Files.save_dir(settings);
			Files.make_dir(dir, 0755);
			string dest = Files.unique_path(dir, Files.stem(path));
			File.new_for_path(path).move(File.new_for_path(dest), FileCopyFlags.NONE);
			history.rename(path, dest);
			return dest;
		}

		/* Unsaved shots are deleted, saved ones go to the trash */
		public void remove(string path) throws Error {
			try {
				if (Files.is_unsaved(path)) {
					FileUtils.unlink(path);
				} else {
					File.new_for_path(path).trash();
				}
			} finally {
				history.remove(path);
			}
		}
	}
}
