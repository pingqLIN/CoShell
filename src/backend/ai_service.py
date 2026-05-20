from abc import ABC, abstractmethod
import asyncio
import random

class AIService(ABC):
    """Abstract base class for AI services."""
    
    @abstractmethod
    async def process_stream(self, text_chunk: str) -> str:
        """Process a chunk of text and return the response."""
        pass

class MockAIService(AIService):
    """Mock AI service for testing the pipeline."""
    
    async def process_stream(self, text_chunk: str) -> str:
        """Simply echoes the text with a mock translation prefix."""
        # Simulate network latency
        await asyncio.sleep(random.uniform(0.1, 0.5))
        
        # specific logic to ignore very short chunks (like prompt chars) to reduce noise
        if len(text_chunk.strip()) < 2:
            return ""
            
        return f"\n> **[Mock AI]**: Analyzed: `{text_chunk.strip()}`\n"

import os
from dotenv import load_dotenv
from openai import AsyncOpenAI
from src.sidecar.config import get_openai_model

class OpenAIService(AIService):
    """Real AI service using OpenAI API."""
    
    def __init__(self):
        load_dotenv()
        api_key = os.getenv("OPENAI_API_KEY")
        if not api_key:
            self.client = None
            print("Warning: OPENAI_API_KEY not found in env.")
        else:
            self.client = AsyncOpenAI(api_key=api_key)
            
        self.system_prompt = (
            "你是 Co-Shell，一個 PowerShell 終端機 AI 助手。請用繁體中文回答。\n\n"
            "規則：\n"
            "1. 直接回答使用者的問題，提供實用的指令範例\n"
            "2. 如果有終端機輸出上下文，分析它並給出建議\n"
            "3. 技術術語保留英文（如 cmdlet, pipeline），但解釋用中文\n"
            "4. 用 Markdown 格式化：程式碼用 ```powershell 區塊\n"
            "5. 回答簡潔但完整，不要只翻譯問題\n"
        )
        self.model = get_openai_model()

    async def process_stream(self, text_chunk: str) -> str:
        if not self.client:
            return "\n> **[Error]**: OPENAI_API_KEY not set.\n"
            
        if len(text_chunk.strip()) < 5:
            return ""

        try:
            response = await self.client.chat.completions.create(
                model=self.model,
                messages=[
                    {"role": "system", "content": self.system_prompt},
                    {"role": "user", "content": f"Terminal Output:\n```\n{text_chunk}\n```"}
                ],
                max_tokens=300
            )
            return "\n" + response.choices[0].message.content + "\n"
        except Exception as e:
            return f"\n> **[API Error]**: {str(e)}\n"
