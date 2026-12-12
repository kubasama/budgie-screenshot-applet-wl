/*
 * The image editor behind the Edit action.
 *
 * The "editor" setting is "none", a preset id or "custom". Presets are found
 * either as a program in PATH or as an installed Flatpak. "custom" uses the
 * "editor-command" setting as a template:
 *
 *     %f  file path        %d  folder
 *     %u  file URI         %n  file name
 *     %%  a literal %
 *
 * Without %f or %u the path is added at the end.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public struct EditorPreset {
		public unowned string id;
		public unowned string name;
		public unowned string? program;   // native binary
		public unowned string? flatpak;   // Flatpak app id
		public unowned string args;       // template, see above
	}

	public enum EditorInstall { MISSING, NATIVE, FLATPAK }

	public class Editors : Object {
		public const string NONE = "none";
		public const string CUSTOM = "custom";

		/* satty and swappy save over the screenshot, so Save/Copy in them just work */
		public const EditorPreset[] PRESETS = {
			{ "satty",   "Satty",   "satty",   null, "--filename %f --output-filename %f --copy-command wl-copy" },
			{ "swappy",  "Swappy",  "swappy",  null, "-f %f -o %f" },
			{ "gradia",  "Gradia",  "gradia",  "be.alexandervanhee.gradia", "%f" },
			{ "ksnip",   "ksnip",   "ksnip",   "org.ksnip.ksnip", "%f" },
			{ "drawing", "Drawing", "drawing", "com.github.maoschanz.drawing", "%f" },
			{ "pinta",   "Pinta",   "pinta",   "com.github.PintaProject.Pinta", "%f" },
			{ "krita",   "Krita",   "krita",   "org.kde.krita", "%f" },
			{ "gimp",    "GIMP",    "gimp",    "org.gimp.GIMP", "%f" }
		};

		private Settings settings;

		public signal void changed();

		public Editors(Settings settings) {
			this.settings = settings;
			if (settings.get_string("editor") == "") migrate();
			settings.changed["editor"].connect(() => changed());
			settings.changed["editor-command"].connect(() => changed());
		}

		public static EditorPreset? find(string id) {
			foreach (var p in PRESETS) {
				if (p.id == id) return p;
			}
			return null;
		}

		public static EditorInstall installed(EditorPreset p) {
			if (p.program != null && Proc.have(p.program)) return EditorInstall.NATIVE;
			if (p.flatpak != null && flatpak_installed(p.flatpak)) return EditorInstall.FLATPAK;
			return EditorInstall.MISSING;
		}

		/* Command that edits `path`, or null when editing is off or the editor is missing */
		public string[]? argv(string path) {
			string id = settings.get_string("editor");
			if (id == CUSTOM) {
				return from_template(settings.get_string("editor-command"), path, false);
			}
			var p = find(id);
			if (p == null) return null;
			switch (installed(p)) {
				case EditorInstall.NATIVE:
					return from_template(Shell.quote(p.program) + " " + p.args, path, false);
				case EditorInstall.FLATPAK:
					return from_template("flatpak run --file-forwarding " + p.flatpak + " " + p.args, path, true);
				default:
					return null;
			}
		}

		/* `forward`: wrap a lone %f in @@ ... @@ so flatpak hands the file to the sandbox */
		public static string[]? from_template(string template, string path, bool forward) {
			string[] tokens;
			try {
				Shell.parse_argv(template.strip(), out tokens);
			} catch (ShellError e) {
				return null; // empty or unbalanced quotes
			}

			string[] argv = {};
			bool placed = false;
			foreach (var t in tokens) {
				if (forward && t == "%f") {
					argv += "@@";
					argv += path;
					argv += "@@";
					placed = true;
				} else {
					argv += expand(t, path, ref placed);
				}
			}
			if (!placed) {
				if (forward) argv += "@@";
				argv += path;
				if (forward) argv += "@@";
			}
			return argv;
		}

		private static string expand(string token, string path, ref bool placed) {
			var sb = new StringBuilder();
			for (int i = 0; i < token.length; i++) {
				if (token[i] != '%' || i + 1 == token.length) {
					sb.append_c(token[i]);
					continue;
				}
				char code = token[++i];
				switch (code) {
					case 'f': sb.append(path); placed = true; break;
					case 'u': sb.append(File.new_for_path(path).get_uri()); placed = true; break;
					case 'd': sb.append(Path.get_dirname(path)); break;
					case 'n': sb.append(Path.get_basename(path)); break;
					case '%': sb.append_c('%'); break;
					default:  sb.append_c('%'); sb.append_c(code); break;
				}
			}
			return sb.str;
		}

		private static bool flatpak_installed(string app_id) {
			string[] roots = { Path.build_filename(Environment.get_user_data_dir(), "flatpak"), "/var/lib/flatpak" };
			foreach (var root in roots) {
				if (FileUtils.test(Path.build_filename(root, "app", app_id), FileTest.IS_DIR)) return true;
			}
			return false;
		}

		/* Older versions only had editor-command; a bare "satty"/"swappy" there
		 * meant the preset, anything else becomes a custom command. */
		private void migrate() {
			string cmd = settings.get_string("editor-command").strip();
			string id = cmd == "" ? NONE : CUSTOM;
			string[] tokens;
			try {
				if (Shell.parse_argv(cmd, out tokens) && tokens.length == 1
						&& find(Path.get_basename(tokens[0])) != null) {
					id = Path.get_basename(tokens[0]);
				}
			} catch (ShellError e) {}
			settings.set_string("editor", id);
		}
	}
}
