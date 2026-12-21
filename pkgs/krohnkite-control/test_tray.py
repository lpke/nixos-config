"""Offscreen tray only; native commands are replaced before creating the tray."""

import os
from pathlib import Path
import unittest
from unittest.mock import Mock, patch

from PyQt6.QtDBus import QDBusPendingCall
from PyQt6.QtWidgets import QApplication

from readiness import StatusProbe

from tray import Tray
from tray_icon import svg_icon


@unittest.skipUnless(os.environ.get('QT_QPA_PLATFORM') == 'offscreen', 'requires isolated Qt')
class TrayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def setUp(self):
        with patch.object(StatusProbe, 'start'):
            self.tray = Tray(self.app)
        self.addCleanup(self.tray.shutdown)

    def test_menu_reports_status_and_keeps_help_and_quit_available(self):
        for running, title in [(True, 'Running'), (False, 'Stopped')]:
            self.tray.update_status(title, '')
            self.assertEqual(self.tray.summary.text(), f'Krohnkite: {title}')
            self.assertFalse(self.tray.summary.isEnabled())
            self.assertEqual(self.tray.actions['start'].isEnabled(), not running)
            for name in ('stop', 'reload', 'restart', 'recover'):
                self.assertEqual(self.tray.actions[name].isEnabled(), running)
            self.assertTrue(self.tray.quit_action.isEnabled())
        self.assertEqual([a.text() for a in self.tray.menu.actions() if a.text()],
                         ['Krohnkite: Stopped', 'Start', 'Stop', 'Reload settings', 'Restart',
                          'Recover KWin scripts', 'Help', 'Quit Krohnkite'])

    def test_menu_dispatches_cli_actions_without_stopping_the_tray_on_stop(self):
        with patch.object(self.tray, 'run') as run:
            self.tray.command('stop')
        run.assert_called_once_with('stop')
        self.assertFalse(self.tray.closing)
        self.assertEqual(self.tray.summary.text(), 'Krohnkite: Stopping')

    def test_only_one_mutation_can_be_pending(self):
        with patch.object(self.tray, 'run') as run:
            self.tray.command('start')
            self.tray.command('quit')
        self.assertEqual(run.call_count, 1)
        self.assertEqual(self.tray.pending, 'start')

    def test_help_window_has_no_command_timeout(self):
        with patch('tray.QProcess'), patch('tray.QTimer') as timer:
            self.tray.command('help')
        timer.return_value.start.assert_not_called()
        self.assertIsNone(self.tray.pending)

    def test_icon_colours_follow_state_and_errors_take_priority(self):
        for status, error, color in [
            ('Running', '', '#ffffff'),
            ('Stopped', '', '#808080'),
            ('Unavailable', '', '#da4453'),
            ('Running', 'Command failed', '#da4453'),
            ('Stopped', 'Command failed', '#da4453'),
        ]:
            self.tray.state = status
            self.tray.error = error
            self.tray.display()
            self.assertEqual(self.tray.tray.icon().cacheKey(), self.tray.icons[color].cacheKey())

    def test_periodic_status_checks_never_launch_a_process(self):
        with patch.object(self.tray.probe, 'start') as start, patch('tray.QProcess') as process:
            self.tray.timer.timeout.emit()
            start.assert_called_once_with()
            process.assert_not_called()

    def test_loaded_needs_readiness_and_never_invokes_reload(self):
        bus = Mock()
        bus.asyncCall.side_effect = lambda msg, _: QDBusPendingCall.fromCompletedCall(msg.createReply([True]))
        probe = StatusProbe(bus)
        done = Mock()
        probe.finished.connect(done)
        probe.start()
        probe.start()
        done.assert_not_called()
        bus.send.assert_called_once()
        self.assertEqual(bus.send.call_args.args[0].arguments(), ['KrohnkiteCheckReady'])
        probe.Ready(False)
        done.assert_called_once_with('Not ready', '')
        bus.unregisterObject.assert_called_once_with('/Status')
        probe.start()
        probe.timed_out()
        self.assertEqual(done.call_args.args[0], 'Not ready')
        probe.Ready(True)
        self.assertEqual(done.call_count, 2)
        probe.start()
        probe.Ready(True)
        done.assert_called_with('Running', '')

    def test_stopped_does_not_invoke_any_shortcut(self):
        bus = Mock()
        bus.asyncCall.side_effect = lambda msg, _: QDBusPendingCall.fromCompletedCall(msg.createReply([False]))
        probe = StatusProbe(bus)
        done = Mock()
        probe.finished.connect(done)
        probe.start()
        done.assert_called_once_with('Stopped', '')
        bus.send.assert_not_called()

    def test_failed_initialisation_keeps_recovery_actions_available(self):
        self.tray.probe.finished.emit('Not ready', '')
        self.assertEqual(self.tray.displayed_icon, '#da4453')
        self.assertEqual(self.tray.summary.text(), 'Krohnkite: Not ready')
        self.assertEqual({k for k, v in self.tray.actions.items() if v.isEnabled()},
                         {'stop', 'restart', 'recover'})

    def test_status_recovery_clears_poll_errors_without_hiding_command_errors(self):
        def finish(action, code, error=b''):
            with patch('tray.QProcess') as process, patch('tray.QTimer'), patch.object(self.tray, 'poll'):
                process.return_value.readAllStandardError.return_value = error
                self.tray.run(action)
                process.return_value.finished.connect.call_args[0][0](code)

        with patch.object(self.tray.tray, 'showMessage'):
            self.tray.update_status('Unavailable', 'Bus unavailable')
            self.assertEqual(self.tray.displayed_icon, '#da4453')
            self.tray.update_status('Stopped', '')
            self.assertEqual(self.tray.displayed_icon, '#808080')
            finish('help', 1, error=b'Terminal failed')
            self.tray.update_status('Stopped', '')
            self.assertEqual(self.tray.displayed_icon, '#da4453')
            self.assertIn('Terminal failed', self.tray.tray.toolTip())
            finish('stop', 0)
            self.assertEqual(self.tray.displayed_icon, '#808080')

    def test_white_icon_uses_shared_renderer_at_fractional_pixel_sizes(self):
        icon = svg_icon(Path(__file__).with_name('tiling.svg'))
        for size in (16, 20, 22, 24, 25, 30, 32, 36):
            pixmap = icon.pixmap(size, size)
            self.assertEqual(pixmap.width(), size)
            pixels = pixmap.toImage()
            opaque = [pixels.pixelColor(x, y) for x in range(size) for y in range(size)
                      if pixels.pixelColor(x, y).alpha() > 200]
            self.assertTrue(opaque)
            self.assertTrue(all((p.red(), p.green(), p.blue()) == (255, 255, 255) for p in opaque))


if __name__ == '__main__':
    unittest.main()
