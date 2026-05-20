import pyte
from textual.widgets import Static
from textual.events import Key
from rich.text import Text
from src.backend.pty_handler import PtyHandler

class TerminalWidget(Static):
    """
    A widget that displays terminal output and sends input to a PTY.
    Uses pyte for VT100 emulation to handle cursor movement correctly.
    """
    can_focus = True

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.pty = PtyHandler(size=(24, 80)) # Default size, should sync with widget
        self.listeners = []
        
        # VT100 Emulation
        self.vt_screen = pyte.Screen(80, 24)
        self.stream = pyte.Stream(self.vt_screen)

    def add_listener(self, callback):
        """Add a callback to receive raw terminal output."""
        self.listeners.append(callback)

    def on_mount(self) -> None:
        """Start the PTY when the widget is mounted."""
        # Initial sync will happen on first layout/resize event usually.
        # But we start PTY here.
        self.pty.set_output_callback(self.on_pty_output)
        self.pty.start()
        self.focus()
        
        # 穩健地嘗試關閉 PSReadLine 預測功能（若支援），然後清空螢幕以保持整潔
        init_cmd = "try { Set-PSReadLineOption -PredictionSource None -ErrorAction SilentlyContinue } catch {}; cls\r"
        self.pty.write(init_cmd)

        # Rendering Throttler: 
        # Instead of updating UI on every packet, we update at fixed 60 FPS (approx 0.016s)
        # We store pending data in a buffer.
        self.pending_data = []
        self.set_interval(0.016, self._refresh_display)

    def on_unmount(self) -> None:
        self.pty.stop()

    def on_resize(self, event) -> None:
        """Handle resize events to sync PTY size."""
        # Textual event.size includes borders usually. 
        # We have solid green border -> 1 cell each side -> total 2 cells width/height reduction.
        cols = max(1, event.size.width - 2)
        rows = max(1, event.size.height - 2)
        
        self.vt_screen.resize(rows, cols)
        self.pty.resize(rows, cols)
        self.process_display()

    def on_pty_output(self, data: str) -> None:
        """Callback for new data from PTY (Thread Context)."""
        # Schedule data processing on main thread
        self.app.call_from_thread(self._buffer_data, data)
        
        # Listeners (AI) still get raw stream immediately for analysis
        for listener in self.listeners:
             self.app.call_from_thread(listener, data)

    def _buffer_data(self, data: str) -> None:
        """Accumulate data in main thread."""
        self.pending_data.append(data)

    def _refresh_display(self) -> None:
        """Periodic render loop (Throttle)."""
        if not self.pending_data:
            return
            
        # Process all pending data in one go
        chunk = "".join(self.pending_data)
        self.pending_data.clear()
        
        # Feed to VT100 emulator
        try:
            self.stream.feed(chunk)
        except Exception:
            pass # Ignore decoding errors during massive stream
            
        # Update UI once
        self.process_display()

    # Removed old _process_output to avoid confusion
    # def _process_output(self, data: str) -> None: ...

    def process_display(self):
        """Render the pyte screen to the widget with cursor."""
        cursor = self.vt_screen.cursor
        lines = []
        
        # pyte.screen.display is a list of strings representing the rows
        for y, row_str in enumerate(self.vt_screen.display):
            line_text = Text(row_str, no_wrap=True) # Textual handles wrapping, but terminal lines are fixed width
            
            # Draw cursor if this is the active line
            if y == cursor.y:
                # Clamp cursor x to line length (handle edge cases)
                cx = cursor.x
                if cx >= len(row_str):
                    cx = len(row_str) - 1
                
                if cx >= 0:
                    # Apply reverse video to the character under cursor
                    # If cursor is at the very end (past content), we might need to append a space to highlight?
                    # pyte usually pads lines with spaces to full width, so row_str should be full width.
                    line_text.stylize("reverse", cx, cx + 1)
            
            lines.append(line_text)
        
        # Join into one Text block
        full_text = Text("\n").join(lines)
        self.update(full_text)


    async def on_key(self, event: Key) -> None:
        """Capture key presses and send to PTY."""
        char = event.character
        
        # Mapping for functional keys
        # Standard VT100/ANSI sequences
        key_map = {
            "enter": "\r",
            "backspace": "\x08",
            "tab": "\t",
            "escape": "\x1b",
            "up": "\x1b[A",
            "down": "\x1b[B",
            "right": "\x1b[C",
            "left": "\x1b[D",
            "home": "\x1b[H",
            "end": "\x1b[F",
            "delete": "\x1b[3~",
            "pageup": "\x1b[5~",
            "pagedown": "\x1b[6~",
            # F keys can be complex, skipping for now
        }
        
        if event.key in key_map:
            char = key_map[event.key]
            
        # If no char found yet (and not mapped), don't send anything
        # (e.g. shift, ctrl by themselves)
        
        if char:
            self.pty.write(char)
        event.stop()
