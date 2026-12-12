/*
 * Small building blocks shared by the popover and the settings view.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl.Widgets {

	/* A popover page */
	public Gtk.Box page() {
		var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 8);
		box.margin = 10;
		box.set_size_request(340, -1);
		return box;
	}

	public Gtk.Label bold(string text) {
		var label = new Gtk.Label("<b>%s</b>".printf(Markup.escape_text(text)));
		label.use_markup = true;
		return label;
	}

	public Gtk.Label dim(string text) {
		var label = new Gtk.Label(text);
		label.get_style_context().add_class("dim-label");
		return label;
	}

	public Gtk.Button text_button(string text) {
		var button = new Gtk.Button.with_label(text);
		button.relief = Gtk.ReliefStyle.NONE;
		return button;
	}

	public Gtk.Button icon_button(string icon, string tooltip) {
		var button = new Gtk.Button.from_icon_name(icon, Gtk.IconSize.BUTTON);
		button.relief = Gtk.ReliefStyle.NONE;
		button.valign = Gtk.Align.CENTER;
		button.tooltip_text = tooltip;
		return button;
	}

	/* A click-to-activate list with an optional empty-state text */
	public Gtk.ListBox list(string? placeholder = null) {
		var list = new Gtk.ListBox();
		list.selection_mode = Gtk.SelectionMode.NONE;
		list.activate_on_single_click = true;
		if (placeholder != null) {
			var label = dim(placeholder);
			label.margin = 18;
			label.show();
			list.set_placeholder(label);
		}
		return list;
	}

	/* Grows with its content up to max_height, then scrolls */
	public Gtk.ScrolledWindow scroller(Gtk.Widget child, int max_height) {
		var scroll = new Gtk.ScrolledWindow(null, null);
		scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;
		scroll.propagate_natural_height = true;
		scroll.max_content_height = max_height;
		scroll.add(child);
		return scroll;
	}

	/* A dim, wrapping line that is only visible while it has text */
	public class Message : Gtk.Label {
		public Message() {
			get_style_context().add_class("dim-label");
			wrap = true;
			max_width_chars = 40;
			no_show_all = true;
		}

		public void show_text(string text) {
			label = text;
			visible = text != "";
		}
	}

	/* One setting per row: label on the left, control on the right */
	public class Form : Gtk.Grid {
		private Settings settings;
		private int rows = 0;

		public Form(Settings settings) {
			this.settings = settings;
			column_spacing = 12;
			row_spacing = 8;
		}

		/* Returns the label, e.g. to hide the row together with the control */
		public Gtk.Label add_row(string text, Gtk.Widget control) {
			var label = new Gtk.Label(text);
			label.halign = Gtk.Align.START;
			label.hexpand = true;
			control.halign = Gtk.Align.END;
			control.valign = Gtk.Align.CENTER;
			attach(label, 0, rows);
			attach(control, 1, rows);
			rows++;
			return label;
		}

		/* A switch bound to `key`. With `needs`, the row says so when that program is missing. */
		public Gtk.Switch add_switch(string text, string key, string? needs = null) {
			var sw = new Gtk.Switch();
			settings.bind(key, sw, "active", SettingsBindFlags.DEFAULT);
			string label = text;
			if (needs != null && !Proc.have(needs)) {
				string missing = _("%s not found").printf(needs);
				sw.tooltip_text = missing;
				label = "%s (%s)".printf(text, missing);
			}
			add_row(label, sw);
			return sw;
		}
	}
}
