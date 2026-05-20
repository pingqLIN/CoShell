"""
Co-Shell Display Pane
右側 AI 翻譯顯示視窗 (使用 Rich Live Display)
"""
import asyncio
import aiohttp
from rich.console import Console
from rich.live import Live
from rich.markdown import Markdown
from rich.panel import Panel
from rich.text import Text
from datetime import datetime

SERVER_URL = 'http://127.0.0.1:8765'
POLL_INTERVAL = 1.0  # 每秒檢查一次是否有新內容


class DisplayPane:
    """AI 回應顯示面板"""
    
    def __init__(self):
        self.console = Console()
        self.content_buffer = []
        self.max_entries = 20
        self.last_response_time = None
    
    def add_response(self, text: str):
        """新增 AI 回應到緩衝區"""
        timestamp = datetime.now().strftime("%H:%M:%S")
        self.content_buffer.append({
            'time': timestamp,
            'text': text
        })
        
        # 保持緩衝區大小
        if len(self.content_buffer) > self.max_entries:
            self.content_buffer = self.content_buffer[-self.max_entries:]
    
    def render(self) -> Panel:
        """渲染當前內容為 Rich Panel"""
        if not self.content_buffer:
            content = Text("🤖 Co-Shell AI Assistant\n\n等待終端機輸出...", style="dim")
        else:
            # 顯示最近的回應
            lines = []
            for entry in self.content_buffer[-5:]:  # 只顯示最近 5 條
                lines.append(f"[dim]{entry['time']}[/dim]")
                lines.append(entry['text'])
                lines.append("")  # 空行分隔
            
            content = "\n".join(lines)
        
        return Panel(
            Markdown(content) if isinstance(content, str) else content,
            title="[bold cyan]AI 翻譯 & 解釋[/bold cyan]",
            border_style="cyan",
            padding=(1, 2)
        )
    
    async def poll_server(self):
        """定期從 server 拉取最新的 AI 回應 (如果有的話)"""
        # 這個版本使用簡單的輪詢
        # 未來可以改用 WebSocket 實現即時推送
        
        # 目前的架構是：PowerShell 主動呼叫 ?? 指令
        # 所以這裡暫時只是顯示靜態內容
        # 真正的更新會透過 watcher -> server -> 這裡的機制
        pass


async def main():
    """主程式"""
    display = DisplayPane()
    
    # 測試資料
    display.add_response(
        "**Get-Help** cmdlet 用於顯示 PowerShell 指令的說明文件。\n\n"
        "```powershell\n"
        "Get-Help Get-Process -Full\n"
        "```"
    )
    
    try:
        with Live(display.render(), console=display.console, refresh_per_second=2) as live:
            while True:
                # 更新顯示
                live.update(display.render())
                await asyncio.sleep(0.5)
                
    except KeyboardInterrupt:
        display.console.print("\n[yellow]👋 Display pane closed[/yellow]")


if __name__ == '__main__':
    asyncio.run(main())
