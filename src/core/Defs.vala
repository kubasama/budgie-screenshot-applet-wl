/*
 * Shared constants and types.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public const string SCHEMA_ID = "io.github.budgiescreenshotwl";
	public const string RESOURCE_PATH = "/io/github/budgiescreenshotwl";
	public const string WINDOWS_HELPER = Config.LIBEXECDIR + "/budgie-screenshot-wl-windows";

	public enum Mode {
		MONITOR,  // one monitor (click it if there are several)
		WINDOW,   // a window picked from the list
		AREA      // drag a rectangle
	}

	/* What can be done with a screenshot. The nick ("open", "copy", ...) is
	 * also the notification action key. */
	public enum ShotAction {
		OPEN, COPY, EDIT, SAVE, SHOW, DELETE;

		public string id() {
			return ((EnumClass) typeof(ShotAction).class_ref()).get_value(this).value_nick;
		}

		public static ShotAction? from_id(string id) {
			unowned EnumValue? v = ((EnumClass) typeof(ShotAction).class_ref()).get_value_by_nick(id);
			if (v == null) return null;
			return (ShotAction) v.value;
		}

		public string label(bool unsaved) {
			switch (this) {
				case OPEN: return _("Open");
				case COPY: return _("Copy to clipboard");
				case EDIT: return _("Edit");
				case SAVE: return _("Save");
				case SHOW: return _("Show in folder");
				default:   return unsaved ? _("Delete") : _("Move to trash");
			}
		}
	}
}
