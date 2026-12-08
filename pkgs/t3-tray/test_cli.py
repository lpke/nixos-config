"""Launch/quit controls cover the Git review helper and tray."""
import subprocess
import unittest
from unittest.mock import patch
from t3_tray import cli


class CommandTests(unittest.TestCase):
    def test_show_starts_helper_and_tray(self):
        with patch("sys.argv", ["t3-tray", "show"]), patch.object(cli.subprocess, "run", return_value=subprocess.CompletedProcess([], 0)) as run:
            self.assertEqual(cli.main(), 0)
        calls = [call.args[0] for call in run.call_args_list]
        self.assertEqual(calls, [["git-review-launcher", "start"], ["systemctl", "--user", "start", "t3-tray.service"]])

    def test_quit_stops_helper_before_queuing_tray_stop(self):
        with patch("sys.argv", ["t3-tray", "quit"]), patch.object(cli.subprocess, "run", return_value=subprocess.CompletedProcess([], 0)) as run:
            self.assertEqual(cli.main(), 0)
        self.assertEqual([c.args[0] for c in run.call_args_list],
                         [["git-review-launcher", "stop"], ["systemctl", "--user", "--no-block", "stop", "t3-tray.service"]])

    def test_failed_quit_keeps_controls_available(self):
        with patch("sys.argv", ["t3-tray", "quit"]), patch.object(cli.subprocess, "run", side_effect=[OSError("offline")]) as run:
            self.assertEqual(cli.main(), 1)
        self.assertEqual(run.call_count, 1)


if __name__ == "__main__":
    unittest.main()
