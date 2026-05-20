from textual.app import App, ComposeResult
from textual.containers import Grid
from textual.widgets import Header, Footer, Static
from src.widgets.terminal_pane import TerminalWidget
from src.widgets.assistant_pane import AssistantWidget
from src.backend.ai_service import OpenAIService, MockAIService
import asyncio
import re

class CoShellApp(App):
    """A Textual app to manage the co-shell TUI."""
    
    CSS = """
    Screen {
        layout: grid;
        grid-size: 2;
        grid-columns: 1fr 1fr;
    }
    
    TerminalWidget {
        border: solid green;
        height: 100%;
    }
    TerminalWidget:focus {
        border: double lightgreen;
    }

    AssistantWidget {
        border: solid blue;
        height: 100%;
    }
    AssistantWidget:focus {
        border: double lightblue;
    }
    """

    # BINDINGS = [("d", "toggle_dark", "Toggle dark mode")]
    
    def __init__(self):
        super().__init__()
        # Use OpenAIService by default
        self.ai_service = OpenAIService()
        self.output_buffer = ""
        self.debounce_timer = None

    def compose(self) -> ComposeResult:
        yield Header()
        # ID is critical for querying if needed, but we keep refs in self
        self.term_widget = TerminalWidget(id="term")
        yield self.term_widget
        
        self.assist_widget = AssistantWidget(id="assist")
        yield self.assist_widget
        
        yield Footer()

    def on_mount(self) -> None:
        """Register listeners when app mounts."""
        # Terminal widget is already yielded, so we can access it
        self.term_widget.add_listener(self.on_terminal_data)

    def on_terminal_data(self, data: str):
        """Receive data from terminal, buffer it, and schedule processing."""
        # Simple buffer to avoid spamming the AI
        self.output_buffer += data
        
        if self.debounce_timer:
            self.debounce_timer.cancel()
        
        # Debounce for 1.5 seconds to capture full command output
        self.debounce_timer = asyncio.create_task(self._process_buffer_later())

    async def _process_buffer_later(self):
        await asyncio.sleep(0.6)
        await self.process_buffer()

    async def process_buffer(self):
        """Send filtered buffer to AI."""
        if not self.output_buffer:
            return
            
        # 1. Clean ANSI codes (remove color codes etc, keeping text)
        # Regex to strip ANSI escape sequences
        ansi_escape = re.compile(r'\x1B(?:[@-Z\\-_]|\[[0-?]*[ -/]*[@-~])')
        text = ansi_escape.sub('', self.output_buffer)
        
        self.output_buffer = "" # Clear buffer
        
        if text.strip():
            # 2. visual indicator
            self.assist_widget.show_loading()
            
            # 3. Call AI Service
            response = await self.ai_service.process_stream(text)
            
            self.assist_widget.hide_loading()
            
            # 4. Update UI
            if response:
                self.assist_widget.update_content(response)

if __name__ == "__main__":
    app = CoShellApp()
    app.run()
