import asyncio
import os
import threading
from typing import Callable, Optional
from winpty import PtyProcess

class PtyHandler:
    """
    Manages a Windows PTY process (ConPTY) via pywinpty.
    Handles reading stdout in a background thread and writing to stdin.
    """
    def __init__(self, size=(24, 80)):
        self.pty: Optional[PtyProcess] = None
        self.rows, self.cols = size
        self.output_callback: Optional[Callable[[str], None]] = None
        self.running = False
        self._thread: Optional[threading.Thread] = None

    def start(self, cmd: str = "powershell.exe"):
        """Starts the PTY process."""
        self.pty = PtyProcess.spawn(cmd, dimensions=(self.rows, self.cols))
        self.running = True
        self._thread = threading.Thread(target=self._read_loop, daemon=True)
        self._thread.start()

    def set_output_callback(self, callback: Callable[[str], None]):
        """Sets the callback function to receive output data."""
        self.output_callback = callback

    def write(self, data: str):
        """Writes data to the PTY stdin."""
        if self.pty and self.running:
            try:
                self.pty.write(data)
            except (EOFError, OSError) as e:
                print(f"Error writing to PTY: {e}")
                self.stop()

    def resize(self, rows: int, cols: int):
        """Resizes the PTY."""
        self.rows = rows
        self.cols = cols
        if self.pty and self.running:
            self.pty.setwinsize(rows, cols)

    def stop(self):
        """Stops the PTY process."""
        self.running = False
        if self.pty:
            self.pty.close()
            self.pty = None

    def _read_loop(self):
        """Background loop to read from PTY stdout."""
        while self.running and self.pty:
            try:
                # read blocking, but timeout allows checking self.running
                data = self.pty.read(1024)
                if data and self.output_callback:
                    self.output_callback(data)
            except Exception as e:
                # EOF or error
                if self.running:
                    print(f"PTY Read Error: {e}")
                break
