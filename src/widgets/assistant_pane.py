from textual.widgets import Static, Markdown
from textual.app import ComposeResult
from textual.containers import VerticalScroll

class AssistantWidget(Static):
    """
    Displays AI analysis/notes. 
    Currently configured as a simple Markdown logger for the 'Translation Mode'.
    """
    
    def compose(self) -> ComposeResult:
        with VerticalScroll(id="assist-scroll"):
            yield Markdown(id="ai-output")

    def on_mount(self) -> None:
        self.output_widget = self.query_one("#ai-output", Markdown)
        self.content_buffer = "### AI Assistant Ready\nWaiting for terminal activity..."
        self.output_widget.update(self.content_buffer)

    def update_content(self, new_text: str):
        """Appends new text to the markdown view."""
        self.content_buffer += new_text
        
        # Limit buffer size to prevent UI lag (keep last 10k chars)
        if len(self.content_buffer) > 12000:
            # Try to cut at a newline to avoid breaking markdown
            cut_index = self.content_buffer.find('\n', len(self.content_buffer) - 10000)
            if cut_index != -1:
                self.content_buffer = "...(truncated)...\n" + self.content_buffer[cut_index+1:]
        
        self.output_widget.update(self.content_buffer)
        self._scroll_down()

    def show_loading(self):
        """Displays a temporary loading indicator."""
        # Append loading text to the *display* but not the *permanent buffer*
        loading_text = "\n\n> ⏳ **AI 正在思考中...**"
        self.output_widget.update(self.content_buffer + loading_text)
        self._scroll_down()

    def hide_loading(self):
        """Removes the loading indicator by restoring the buffer."""
        self.output_widget.update(self.content_buffer)
        self._scroll_down()

    def _scroll_down(self):
        self.query_one("#assist-scroll").scroll_end(animate=False)
