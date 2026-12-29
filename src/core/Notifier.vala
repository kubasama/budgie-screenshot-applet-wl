/*
 * Desktop notifications after a capture, with Open / Save / Show / Edit actions.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

namespace ScreenshotWl {

	[DBus (name = "org.freedesktop.Notifications")]
	interface Notifications : Object {
		public abstract async uint32 notify(string app_name, uint32 replaces_id, string app_icon,
			string summary, string body, string[] actions,
			HashTable<string, Variant> hints, int32 expire_timeout) throws Error;
		public signal void action_invoked(uint32 id, string action_key);
	}

	public class Notifier : Object {
		private const ShotAction[] ACTIONS = { ShotAction.OPEN, ShotAction.SAVE, ShotAction.SHOW, ShotAction.EDIT };

		private Shots shots;
		private Notifications? bus = null;
		private HashTable<uint32, string> sent = new HashTable<uint32, string>(direct_hash, direct_equal);

		public Notifier(Shots shots, Capture capture) {
			this.shots = shots;
			Bus.get_proxy.begin<Notifications>(BusType.SESSION, "org.freedesktop.Notifications",
				"/org/freedesktop/Notifications", DBusProxyFlags.NONE, null, (obj, res) => {
					try {
						bus = Bus.get_proxy.end(res);
						bus.action_invoked.connect(on_action);
					} catch (Error e) {
						warning("No notification service: %s", e.message);
					}
				});

			capture.taken.connect((path, copied) => on_taken.begin(path, copied));
			capture.failed.connect((msg) => send.begin("dialog-error", _("Screenshot failed"), msg, {}, null));
			capture.dialog_picked.connect(() => send.begin("camera-photo", _("Select the dialog"),
				_("Dialogs can't be captured on their own. Drag over it instead."), {}, null));
		}

		private async void on_taken(string path, bool copied) {
			if (!shots.settings.get_boolean("show-notification")) return;

			bool unsaved = Files.is_unsaved(path);
			string[] actions = { "default", ShotAction.OPEN.label(unsaved) };
			foreach (var a in ACTIONS) {
				if (!shots.can(a, path)) continue;
				actions += a.id();
				actions += a.label(unsaved);
			}

			string body;
			if (unsaved) {
				body = _("Copied to clipboard (not saved)");
			} else {
				body = Path.get_basename(path);
				if (copied) body += "\n" + _("Copied to clipboard");
			}

			uint32 id = yield send("camera-photo", _("Screenshot taken"), body, actions, path);
			if (id != 0) sent.insert(id, path);
		}

		/* Returns the notification id, 0 if nothing was shown */
		private async uint32 send(string icon, string summary, string body, string[] actions, string? image) {
			if (bus == null) return 0;
			var hints = new HashTable<string, Variant>(str_hash, str_equal);
			hints.insert("transient", new Variant.boolean(true));
			if (image != null) {
				hints.insert("image-path", new Variant.string(File.new_for_path(image).get_uri()));
			}
			try {
				return yield bus.notify(_("Screenshot"), 0, icon, summary, body, actions, hints, 5000);
			} catch (Error e) {
				warning("Notify failed: %s", e.message);
				return 0;
			}
		}

		private void on_action(uint32 id, string key) {
			string? path = sent.get(id);
			if (path == null) return;
			sent.remove(id);
			if (!FileUtils.test(path, FileTest.EXISTS)) return;

			ShotAction? action = key == "default" ? ShotAction.OPEN : ShotAction.from_id(key);
			if (action == null) return;
			try {
				if (action == ShotAction.SAVE) {
					Files.show_in_folder(shots.save(path)); // show where it went
				} else {
					shots.run.begin(action, path);
				}
			} catch (Error e) {
				warning("%s failed: %s", key, e.message);
			}
		}
	}
}
