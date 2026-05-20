"""
Co-Shell Sidecar Server
Lightweight HTTP server for PowerShell ↔ AI communication.
"""
import asyncio
import logging
import sys
import os
from aiohttp import web

# Add parent directory to path for imports
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(__file__))))
from src.backend.ai_service import AIService, MockAIService, OpenAIService
from src.sidecar.config import get_ai_mode, get_host, get_port

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s | %(levelname)s | %(message)s'
)
logger = logging.getLogger(__name__)

# Server configuration
HOST = get_host()
PORT = get_port()


class CoShellServer:
    """Main server class handling PowerShell requests."""
    
    def __init__(self):
        self.context_buffer: list[str] = []
        self.max_context_lines = 100
        
        self.ai_mode = get_ai_mode()
        self.ai_service: AIService | None = self._create_ai_service()

    def _create_ai_service(self) -> AIService | None:
        """Create the configured AI service without hiding the selected mode."""
        if self.ai_mode == "mock":
            logger.info("AI service initialized (mock)")
            return MockAIService()

        try:
            service = OpenAIService()
            logger.info("AI service initialized (OpenAI)")
            return service
        except Exception as e:
            logger.warning(f"AI service failed to init: {e}")
            return None
    
    def update_context(self, lines: list[str]) -> None:
        """Update the context buffer with new lines."""
        self.context_buffer.extend(lines)
        # Keep only last N lines
        if len(self.context_buffer) > self.max_context_lines:
            self.context_buffer = self.context_buffer[-self.max_context_lines:]
    
    def get_context(self) -> str:
        """Get the current context as a single string."""
        return '\n'.join(self.context_buffer)


# Global server instance
server = CoShellServer()


async def health_handler(request: web.Request) -> web.Response:
    """Health check endpoint."""
    return web.json_response({
        'status': 'ok',
        'service': 'coshell-sidecar',
        'version': '0.1.0',
        'host': HOST,
        'port': PORT,
        'ai_mode': server.ai_mode
    })


async def chat_handler(request: web.Request) -> web.Response:
    """
    Handle chat requests from PowerShell.
    
    Expected JSON body:
    {
        "query": "user question",
        "context": "optional additional context"
    }
    """
    try:
        data = await request.json()
        query = data.get('query', '')
        extra_context = data.get('context', '')
        
        logger.info(f"Received query: {query[:50]}...")
        
        # Build context from buffer + extra
        context_text = server.get_context()
        if extra_context:
            context_text = f"{context_text}\n{extra_context}"
        
        # Use AI service for real response
        if server.ai_service:
            # Build prompt with context
            if context_text.strip():
                prompt = f"Recent terminal output:\n```\n{context_text[-2000:]}\n```\n\nUser question: {query}"
            else:
                prompt = query
            
            response_text = await server.ai_service.process_stream(prompt)
        else:
            # Fallback echo
            response_text = f"Echo: {query}"
            if context_text:
                response_text += f"\n[Context: {len(context_text)} chars available]"
        
        return web.json_response({
            'success': True,
            'response': response_text.strip() if response_text else "No response generated."
        })
        
    except Exception as e:
        logger.error(f"Error processing request: {e}")
        return web.json_response({
            'success': False,
            'error': str(e)
        }, status=400)


async def context_handler(request: web.Request) -> web.Response:
    """
    Receive context updates (transcript lines) from watcher.
    
    Expected JSON body:
    {
        "lines": ["line1", "line2", ...]
    }
    """
    try:
        data = await request.json()
        lines = data.get('lines', [])
        server.update_context(lines)
        logger.info(f"Context updated: +{len(lines)} lines")
        return web.json_response({'success': True})
    except Exception as e:
        return web.json_response({'success': False, 'error': str(e)}, status=400)


def create_app() -> web.Application:
    """Create and configure the aiohttp application."""
    app = web.Application()
    
    # Add routes
    app.router.add_get('/health', health_handler)
    app.router.add_post('/api/chat', chat_handler)
    app.router.add_post('/api/context', context_handler)
    
    return app


def main():
    """Entry point for the server."""
    logger.info(f"Starting Co-Shell Sidecar Server on {HOST}:{PORT}")
    app = create_app()
    web.run_app(app, host=HOST, port=PORT, print=None)


if __name__ == '__main__':
    main()
