"""
Co-Shell Transcript Watcher
Monitors PowerShell transcript file for changes and updates context buffer.
"""
import asyncio
import os
import re
from pathlib import Path
from typing import Callable, Optional
import aiohttp

# ANSI escape sequence pattern
ANSI_ESCAPE = re.compile(r'\x1B(?:[@-Z\\-_]|\[[0-?]*[ -/]*[@-~])')


class TranscriptWatcher:
    """
    Watches a transcript file for changes and sends new lines to the server.
    Uses polling-based approach for simplicity and Windows compatibility.
    """
    
    def __init__(
        self,
        transcript_path: str,
        server_url: str = 'http://127.0.0.1:8765',
        poll_interval: float = 0.5,
        max_lines: int = 100
    ):
        self.transcript_path = Path(transcript_path)
        self.server_url = server_url
        self.poll_interval = poll_interval
        self.max_lines = max_lines
        
        self._last_position = 0
        self._last_mtime = 0.0
        self._running = False
        self._buffer: list[str] = []
    
    def clean_line(self, line: str) -> str:
        """Remove ANSI codes and clean up a line."""
        # Remove ANSI escape sequences
        cleaned = ANSI_ESCAPE.sub('', line)
        # Strip trailing whitespace but keep leading (indentation)
        return cleaned.rstrip()
    
    def is_noise(self, line: str) -> bool:
        """Filter out noise lines from transcript."""
        stripped = line.strip()
        
        # Skip empty lines
        if not stripped:
            return True
        
        # Skip transcript header/footer
        noise_patterns = [
            'Transcript started',
            'Transcript stopped',
            '**********************',
            'Start time:',
            'End time:',
            'Username:',
            'RunAs User:',
            'Configuration Name:',
            'Machine:',
            'Host Application:',
            'Process ID:',
            'PSVersion:',
            'PSEdition:',
            'PSCompatibleVersions:',
            'BuildVersion:',
            'CLRVersion:',
            'WSManStackVersion:',
            'PSRemotingProtocolVersion:',
            'SerializationVersion:',
        ]
        
        for pattern in noise_patterns:
            if stripped.startswith(pattern):
                return True
        
        return False
    
    async def send_to_server(self, lines: list[str]) -> bool:
        """Send new lines to the context endpoint."""
        if not lines:
            return True
        
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(
                    f'{self.server_url}/api/context',
                    json={'lines': lines},
                    timeout=aiohttp.ClientTimeout(total=2)
                ) as resp:
                    return resp.status == 200
        except Exception:
            return False
    
    async def check_for_updates(self) -> list[str]:
        """Check transcript file for new content."""
        if not self.transcript_path.exists():
            return []
        
        try:
            stat = self.transcript_path.stat()
            mtime = stat.st_mtime
            
            # No changes
            if mtime <= self._last_mtime:
                return []
            
            self._last_mtime = mtime
            
            # Read new content
            with open(self.transcript_path, 'r', encoding='utf-8', errors='replace') as f:
                f.seek(self._last_position)
                new_content = f.read()
                self._last_position = f.tell()
            
            if not new_content:
                return []
            
            # Process lines
            new_lines = []
            for line in new_content.splitlines():
                cleaned = self.clean_line(line)
                if not self.is_noise(cleaned):
                    new_lines.append(cleaned)
            
            return new_lines
            
        except Exception:
            return []
    
    async def run(self) -> None:
        """Main watcher loop."""
        self._running = True
        print(f"👁️ Watching: {self.transcript_path}")
        
        while self._running:
            new_lines = await self.check_for_updates()
            
            if new_lines:
                self._buffer.extend(new_lines)
                # Trim buffer
                if len(self._buffer) > self.max_lines:
                    self._buffer = self._buffer[-self.max_lines:]
                
                # Send to server
                await self.send_to_server(new_lines)
                print(f"📤 Sent {len(new_lines)} lines to server")
            
            await asyncio.sleep(self.poll_interval)
    
    def stop(self) -> None:
        """Stop the watcher."""
        self._running = False


async def main():
    """Standalone watcher for testing."""
    import sys
    
    transcript_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.environ.get('TEMP', '/tmp'),
        'coshell_session.log'
    )
    
    watcher = TranscriptWatcher(transcript_path)
    
    try:
        await watcher.run()
    except KeyboardInterrupt:
        watcher.stop()
        print("\n🛑 Watcher stopped")


if __name__ == '__main__':
    asyncio.run(main())
