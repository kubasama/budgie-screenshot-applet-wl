/*
 * Running external programs (grim, slurp, wl-copy, editors, ...).
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl.Proc {

	public class Output {
		public bool ok;
		public string output;  // stdout, stripped
		public string errors;  // stderr, stripped
	}

	public bool have(string program) {
		return Environment.find_program_in_path(program) != null;
	}

	public void require(string program) throws Error {
		if (!have(program)) {
			throw new IOError.NOT_FOUND("%s", _("%s not found").printf(program));
		}
	}

	public async void sleep(uint ms) {
		Timeout.add(ms, () => {
			sleep.callback();
			return Source.REMOVE;
		});
		yield;
	}

	/* Fire and forget */
	public void spawn(string[] argv) {
		try {
			new Subprocess.newv(argv, SubprocessFlags.NONE);
		} catch (Error e) {
			warning("Failed to run %s: %s", argv[0], e.message);
		}
	}

	/* Run to completion and collect the output */
	public async Output run(string[] argv) throws Error {
		var proc = new Subprocess.newv(argv, SubprocessFlags.STDOUT_PIPE | SubprocessFlags.STDERR_PIPE);
		string? out_str, err_str;
		yield proc.communicate_utf8_async(null, null, out out_str, out err_str);
		return new Output() {
			ok = proc.get_successful(),
			output = (out_str ?? "").strip(),
			errors = (err_str ?? "").strip()
		};
	}

	/* Put a PNG file on the Wayland clipboard */
	public async void copy_png(string path) throws Error {
		if (!have("wl-copy")) {
			throw new IOError.NOT_FOUND("%s", _("wl-copy not found (install wl-clipboard)"));
		}
		uint8[] data;
		FileUtils.get_data(path, out data);
		var proc = new Subprocess.newv({ "wl-copy", "--type", "image/png" },
			SubprocessFlags.STDIN_PIPE | SubprocessFlags.STDOUT_SILENCE | SubprocessFlags.STDERR_SILENCE);
		yield proc.communicate_async(new Bytes(data), null, null, null);
	}
}
