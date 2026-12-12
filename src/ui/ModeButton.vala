/*
 * The big Screen / Window / Selection buttons.
 *
 * Classic: bundled PNGs from Stefan Ric's budgie-screenshot-applet (64px + @2x).
 * Budgie:  Budgie Screenshot's symbolic SVGs (bsw-select<name>-symbolic), tinted
 *          with the theme colour.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class ModeButton : Gtk.Button {
		private const int SIZE = 64;

		private Settings settings;
		private string icon;
		private Gtk.Image picture;

		/* icon: "screen", "window" or "selection" */
		public ModeButton(Settings settings, string icon, string text) {
			this.settings = settings;
			this.icon = icon;
			relief = Gtk.ReliefStyle.NONE;

			picture = new Gtk.Image();
			picture.set_size_request(SIZE, SIZE);
			picture.realize.connect(reload);
			picture.notify["scale-factor"].connect(() => reload());
			picture.style_updated.connect(() => {
				if (budgie_style()) reload(); // symbolic icons follow the theme colour
			});
			settings.changed["icon-style"].connect(() => reload());

			var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
			box.margin = 6;
			box.pack_start(picture, false, false, 0);
			box.pack_start(new Gtk.Label(text), false, false, 0);
			add(box);
			reload();
		}

		private bool budgie_style() {
			return settings.get_string("icon-style") == "budgie";
		}

		private void reload() {
			if (budgie_style()) {
				picture.set_from_icon_name("bsw-select%s-symbolic".printf(icon), Gtk.IconSize.DIALOG);
				picture.pixel_size = 48;
				return;
			}

			int scale = int.max(1, picture.get_scale_factor());
			string path = "%s/icons/%s%s.png".printf(RESOURCE_PATH, icon, scale >= 2 ? "@2x" : "");
			try {
				var pix = new Gdk.Pixbuf.from_resource(path);
				int target = SIZE * scale;
				if (pix.width != target) pix = pix.scale_simple(target, target, Gdk.InterpType.BILINEAR);
				picture.pixel_size = -1;
				picture.set_from_surface(Gdk.cairo_surface_create_from_pixbuf(pix, scale, picture.get_window()));
			} catch (Error e) {
				warning("Icon %s: %s", path, e.message);
			}
		}
	}
}
