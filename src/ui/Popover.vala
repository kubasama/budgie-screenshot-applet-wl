/*
 * The applet popover: options, mode buttons, status line and history,
 * plus a second page for picking a window.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	public class ScreenshotPopover : Budgie.Popover {
		private Gtk.Stack stack;
		private Gtk.Button screen_button;
		private Gtk.SpinButton delay;
		private Widgets.Message status;
		private WindowPage windows;
		private HistoryView history;

		public signal void capture_requested(Mode mode, string? window_id);

		public ScreenshotPopover(Gtk.Widget relative_to, Settings settings, Capture capture, Shots shots) {
			Object(relative_to: relative_to);
			get_style_context().add_class("screenshot-wl-popover");

			windows = new WindowPage();
			windows.back.connect(() => stack.visible_child_name = "main");
			windows.picked.connect((id) => capture_requested(Mode.WINDOW, id));

			stack = new Gtk.Stack();
			stack.transition_type = Gtk.StackTransitionType.SLIDE_LEFT_RIGHT;
			stack.vhomogeneous = false;
			stack.interpolate_size = true;
			stack.add_named(main_page(settings, capture, shots), "main");
			stack.add_named(windows, "windows");
			add(stack);
			stack.show_all();

			capture.failed.connect(status.show_text);
			capture.taken.connect(() => status.show_text(""));

			map.connect(() => Idle.add(() => {
				if (stack.visible_child_name == "main") screen_button.grab_focus();
				// GTK selects the spin button's text when the popover opens; clear it
				delay.select_region(0, 0);
				return Source.REMOVE;
			}));
		}

		/* Call before showing the popover */
		public void reset_page() {
			history.refresh();
			stack.set_visible_child_full("main", Gtk.StackTransitionType.NONE);
			screen_button.grab_focus();
		}

		private Gtk.Widget main_page(Settings settings, Capture capture, Shots shots) {
			delay = new Gtk.SpinButton.with_range(0, 60, 1);
			delay.width_chars = 2;
			settings.bind("delay", delay, "value", SettingsBindFlags.DEFAULT);

			var options = new Widgets.Form(settings);
			options.margin_start = options.margin_end = 4;
			options.add_row(_("Delay in seconds"), delay);
			options.add_switch(_("Show pointer"), "include-pointer");
			options.add_switch(_("Save to disk"), "save-to-disk");

			screen_button = new ModeButton(settings, "screen", _("Screen"));
			screen_button.clicked.connect(() => capture_requested(Mode.MONITOR, null));
			var window_button = new ModeButton(settings, "window", _("Window"));
			window_button.clicked.connect(() => {
				if (capture.window_supported) {
					stack.visible_child_name = "windows";
					windows.load();
				} else {
					status.show_text(capture.window_unsupported_reason);
				}
			});
			var area_button = new ModeButton(settings, "selection", _("Selection"));
			area_button.clicked.connect(() => capture_requested(Mode.AREA, null));

			var modes = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);
			modes.homogeneous = true;
			modes.pack_start(screen_button);
			modes.pack_start(window_button);
			modes.pack_start(area_button);

			status = new Widgets.Message();

			history = new HistoryView(settings, shots);
			history.problem.connect(status.show_text);
			history.done.connect(() => hide());

			var root = Widgets.page();
			root.pack_start(options, false, false, 0);
			root.pack_start(new Gtk.Separator(Gtk.Orientation.HORIZONTAL), false, false, 2);
			root.pack_start(modes, false, false, 0);
			root.pack_start(status, false, false, 0);
			root.pack_start(history, true, true, 0);
			return root;
		}
	}
}
