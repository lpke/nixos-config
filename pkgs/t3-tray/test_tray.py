"""Status polling, menu controls, HiDPI publishing and clean teardown for Git review."""

import sys
from pathlib import Path
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

from PyQt6.QtCore import QTimer
from PyQt6.QtWidgets import QApplication, QSystemTrayIcon

from t3_tray.tray import MENU_RIGHT_GUTTER, Tray, TRANSPORTS
from t3_tray.icons import AQUA, RED, icon_svg
from tray_icon import ICON_SIZES, svg_icon


class TrayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])
        cls.app.setQuitOnLastWindowClosed(False)

    def setUp(self):
        with patch.object(Tray, "tick"):
            self.tray = Tray(self.app)
        self.tray.timer.stop()
        self.addCleanup(self.tray.shutdown)

    def test_ready_and_stopped_states_color_ring_appropriately(self):
        for ready in (False, True):
            with self.subTest(ready=ready):
                self.tray.update("review", {"connected": ready, "active": ready, "status": "Ready" if ready else "Paused"})
                self.assertEqual(self.tray.icon_state, (ready,))
                self.assertEqual(self.tray.tray.icon().cacheKey(), self.tray.icons[(ready,)].cacheKey())
                svg = ElementTree.fromstring(icon_svg(ready))
                ring, _glyph = list(svg)
                self.assertEqual(ring.get("stroke"), AQUA if ready else RED)
                self.assertIsNone(ring.get("stroke-dasharray"))

    def test_primary_click_opens_menu_and_other_clicks_keep_native_handling(self):
        with patch.object(self.tray.menu, "popup") as popup:
            self.tray.tray.activated.emit(QSystemTrayIcon.ActivationReason.Trigger)
            popup.assert_called_once()
            popup.reset_mock()
            for reason in (QSystemTrayIcon.ActivationReason.Context,
                           QSystemTrayIcon.ActivationReason.MiddleClick):
                self.tray.tray.activated.emit(reason)
            popup.assert_not_called()
        self.assertIs(self.tray.tray.contextMenu(), self.tray.menu)

    def test_same_state_does_not_republish_icon(self):
        with patch.object(self.tray.tray, "setIcon") as publish:
            self.tray.display()
            self.tray.update("review", {"connected": False, "status": "Paused"})
            publish.assert_not_called()
            self.tray.update("review", {"connected": True, "status": "Ready"})
            self.assertEqual(publish.call_count, 1)

    def test_submenu_dispatches_review_helper(self):
        with patch.object(self.tray, "command") as command:
            menu = self.tray.actions["review"]["menu"]
            for label, argument in [("Start", "start"), ("Pause", "stop"), ("Help", "help")]:
                action = next(action for action in menu.actions() if action.text() == label)
                action.setEnabled(True)
                action.trigger()
                command.assert_called_with("git-review-launcher", [argument])

    def test_quit_waits_for_pending_controls(self):
        pending = object()
        self.tray.pending_controls.add(pending)
        with patch.object(self.tray, "command") as command:
            next(a for a in self.tray.menu.actions() if a.text() == "Quit").trigger()
            command.assert_not_called()
            self.tray.pending_controls.clear()
            self.tray.finish_quit()
            command.assert_called_once_with("t3-tray", ["quit"])
            self.tray.finish_quit()
            self.assertEqual(command.call_count, 1)

    def test_polling_never_duplicates_pending_checks(self):
        with patch.object(self.tray, "command") as command:
            self.tray.tick()
            self.assertEqual(command.call_count, 1)
            self.tray.tick()
            self.assertEqual(command.call_count, 1)
            self.tray.polling.discard("review")
            self.tray.tick()
            self.assertEqual(command.call_count, 2)
            command.assert_called_with("git-review-launcher", ["status", "--json"], polling="review")

    def test_missing_review_helper_is_unavailable(self):
        self.tray.polling.add("review")
        self.tray.command("/no/such/git-review-launcher", ["status", "--json"], polling="review")
        process = next(iter(self.tray.commands))
        self.assertFalse(process.waitForStarted(1000))
        self.assertFalse(self.tray.polling)
        self.assertEqual(self.tray.states["review"]["status"], "Helper unavailable")
        self.assertFalse(self.tray.actions["review"]["start"].isEnabled())
        self.assertFalse(self.tray.actions["review"]["pause"].isEnabled())

    def test_old_or_malformed_review_status_disables_start_and_releases_poll(self):
        for output in ('old launcher output', '{}', '{"connected":"yes","active":true}'):
            with self.subTest(output=output):
                self.tray.polling.add("review")
                self.tray.command(sys.executable, ["-c", "print(" + repr(output) + ")"], polling="review")
                process = next(iter(self.tray.commands))
                self.assertTrue(process.waitForFinished(3000))
                self.assertFalse(self.tray.polling)
                self.assertFalse(self.tray.actions["review"]["start"].isEnabled())
                self.assertEqual(self.tray.states["review"]["status"], "Helper unavailable")

    def test_hung_review_status_times_out(self):
        self.tray.polling.add("review")
        self.tray.command(sys.executable, ["-c", "import time; time.sleep(60)"], polling="review")
        process = next(iter(self.tray.commands))
        self.assertTrue(process.waitForStarted(1000))
        process.findChild(QTimer).timeout.emit()
        self.assertTrue(process.waitForFinished(3000))
        self.assertFalse(self.tray.polling)
        self.assertEqual(self.tray.states["review"]["detail"], "Git review status timed out.")

    def test_missing_review_dependencies_still_allow_pausing_an_active_listener(self):
        self.tray.update("review", {"connected": False, "active": True, "available": False,
                                    "status": "Dependency missing", "detail": "Neovim is unavailable"})
        self.assertTrue(self.tray.actions["review"]["pause"].isEnabled())
        self.assertFalse(self.tray.actions["review"]["start"].isEnabled())

    def test_unhealthy_review_listener_can_be_repaired_with_start(self):
        self.tray.update("review", {"connected": False, "active": True, "available": True,
                                    "status": "stopped", "detail": "Authorisation key is missing"})
        self.assertTrue(self.tray.actions["review"]["start"].isEnabled())
        self.assertTrue(self.tray.actions["review"]["pause"].isEnabled())

    def test_shutdown_stops_pending_checks_and_prevents_further_work(self):
        self.tray.polling.add("review")
        self.tray.command(sys.executable, ["-c", "import time; time.sleep(60)"], polling="review")
        process = next(iter(self.tray.commands))
        self.assertTrue(process.waitForStarted(1000))
        self.tray.shutdown()
        self.assertEqual(process.state(), process.ProcessState.NotRunning)
        self.assertFalse(self.tray.commands)
        self.assertFalse(self.tray.polling)
        self.assertFalse(self.tray.timer.isActive())
        self.tray.tick()
        self.assertFalse(self.tray.commands)

    def test_full_submenu_labels_keep_a_right_gutter_before_native_arrows(self):
        labels = [action.text() for action in self.tray.menu.actions() if action.menu()]
        self.assertEqual(labels, [title + MENU_RIGHT_GUTTER for title, _ in TRANSPORTS.values()])
        self.assertTrue(all(label.endswith("\u00a0" * 3) for label in labels))

    def test_icons_expose_original_svg_and_fractional_scale_fallbacks(self):
        for icon in self.tray.icons.values():
            source = Path(icon.name())
            self.assertTrue(source.is_absolute() and source.suffix == ".svg" and source.is_file())
            self.assertIn('viewBox="0 0 32 32"', source.read_text())
            self.assertEqual({size.width() for size in icon.availableSizes()}, set(ICON_SIZES))
            for size in (22, 25, 28, 30, 44, 48, 64):
                pixmap = icon.pixmap(size, size)
                self.assertEqual((pixmap.width(), pixmap.height()), (size, size))
                self.assertFalse(pixmap.isNull())
        with self.assertRaises(ValueError):
            svg_icon("not an SVG")


if __name__ == "__main__":
    unittest.main()
