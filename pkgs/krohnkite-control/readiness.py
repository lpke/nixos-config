"""Read-only KWin status probe shared by the tray and the CLI."""

from PyQt6.QtCore import QObject, QTimer, pyqtClassInfo, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBusConnection, QDBusMessage, QDBusPendingCallWatcher, QDBusPendingReply


SERVICE = 'io.github.lpke.KrohnkiteStatus'
PLUGIN = 'krohnkite'
INTERFACE = 'org.kde.kwin.Scripting'


@pyqtClassInfo('D-Bus Interface', SERVICE)
class StatusProbe(QObject):
    """Check registration first, then ask the loaded driver if startup finished."""

    finished = pyqtSignal(str, str)

    def __init__(self, bus):
        super().__init__()
        self.bus = bus
        self.watcher = None
        self.listening = False
        self.timeout = QTimer(self)
        self.timeout.setSingleShot(True)
        self.timeout.timeout.connect(self.timed_out)
        self.retry = QTimer(self)
        self.retry.setSingleShot(True)
        self.retry.timeout.connect(self.ask_driver)

    def start(self):
        if self.watcher or self.timeout.isActive():
            return
        message = QDBusMessage.createMethodCall('org.kde.KWin', '/Scripting', INTERFACE, 'isScriptLoaded')
        message.setAutoStartService(False)
        message.setArguments([PLUGIN])
        self.watcher = QDBusPendingCallWatcher(self.bus.asyncCall(message, 2000), self)
        # Qt may complete synchronously on a disconnected bus.
        if self.watcher.isFinished():
            self.loaded(self.watcher)
        else:
            self.watcher.finished.connect(self.loaded)

    def loaded(self, watcher):
        if watcher is not self.watcher:
            return
        self.watcher = None
        reply = QDBusPendingReply(watcher)
        watcher.deleteLater()
        if reply.isError():
            self.finish('Unavailable', reply.error().message())
        elif not reply.value():
            self.finish('Stopped')
        else:
            self.timeout.start(1500)
            self.ask_driver()

    def ask_driver(self):
        # A concurrent CLI or tray probe may briefly own the reply address.
        # Keep this separate from the settings reload acknowledgement.
        if not self.bus.registerService(SERVICE):
            self.retry.start(50)
            return
        if not self.bus.registerObject('/Status', self, QDBusConnection.RegisterOption.ExportAllSlots):
            self.bus.unregisterService(SERVICE)
            self.finish('Unavailable', 'Could not register the status handler.')
            return
        self.listening = True
        message = QDBusMessage.createMethodCall('org.kde.kglobalaccel', '/component/kwin',
                                                'org.kde.kglobalaccel.Component', 'invokeShortcut')
        message.setAutoStartService(False)
        message.setArguments(['KrohnkiteCheckReady'])
        if not self.bus.send(message):
            self.finish('Unavailable', self.bus.lastError().message())

    @pyqtSlot(bool)
    def Ready(self, ready):
        if self.listening:
            self.finish('Running' if ready else 'Not ready')

    def timed_out(self):
        if self.listening:
            self.finish('Not ready', 'The loaded script did not respond. Try Restart.')
        else:
            self.finish('Unavailable', 'Could not acquire the status reply address.')

    def cancel(self):
        if self.watcher:
            self.watcher.deleteLater()
            self.watcher = None
        self.timeout.stop()
        self.retry.stop()
        if self.listening:
            self.listening = False
            self.bus.unregisterObject('/Status')
            self.bus.unregisterService(SERVICE)

    def finish(self, state, error=''):
        self.cancel()
        self.finished.emit(state, error)
