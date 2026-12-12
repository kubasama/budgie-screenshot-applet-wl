/*
 * Where screenshots live and how to hand them to the desktop.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl.Files {

	/* The screenshots folder (setting, or ~/Pictures/Screenshots) */
	public string save_dir(Settings settings) {
		string dir = settings.get_string("save-path").strip();
		if (dir.has_prefix("~")) {
			dir = Environment.get_home_dir() + dir.substring(1);
		}
		if (dir == "") {
			string pics = Environment.get_user_special_dir(UserDirectory.PICTURES) ?? Environment.get_home_dir();
			dir = Path.build_filename(pics, "Screenshots");
		}
		return dir;
	}

	/* Where "don't save" screenshots live; wiped on logout */
	public string temp_dir() {
		return Path.build_filename(Environment.get_user_runtime_dir(), "budgie-screenshot-wl");
	}

	public bool is_unsaved(string path) {
		return path.has_prefix(temp_dir() + "/");
	}

	public void make_dir(string dir, int mode) throws Error {
		if (DirUtils.create_with_parents(dir, mode) != 0) {
			throw new IOError.FAILED("%s", _("Cannot create %s").printf(dir));
		}
	}

	/* dir/base_name.png, or dir/base_name (2).png etc. if taken */
	public string unique_path(string dir, string base_name) {
		string path = Path.build_filename(dir, base_name + ".png");
		for (int i = 2; FileUtils.test(path, FileTest.EXISTS); i++) {
			path = Path.build_filename(dir, "%s (%d).png".printf(base_name, i));
		}
		return path;
	}

	/* File name without the .png */
	public string stem(string path) {
		string name = Path.get_basename(path);
		return name.has_suffix(".png") ? name.substring(0, name.length - 4) : name;
	}

	public void open(string path) {
		try {
			AppInfo.launch_default_for_uri(File.new_for_path(path).get_uri(), null);
		} catch (Error e) {
			warning("Failed to open %s: %s", path, e.message);
		}
	}

	/* Highlight the file in the file manager, fall back to opening its folder */
	public void show_in_folder(string path) {
		show_items.begin(File.new_for_path(path).get_uri(), (obj, res) => {
			try {
				show_items.end(res);
			} catch (Error e) {
				open(Path.get_dirname(path));
			}
		});
	}

	private async void show_items(string uri) throws Error {
		var conn = yield Bus.get(BusType.SESSION);
		yield conn.call("org.freedesktop.FileManager1", "/org/freedesktop/FileManager1",
			"org.freedesktop.FileManager1", "ShowItems",
			new Variant.tuple({ new Variant.strv({ uri }), new Variant.string("") }),
			null, DBusCallFlags.NONE, 3000, null);
	}
}
