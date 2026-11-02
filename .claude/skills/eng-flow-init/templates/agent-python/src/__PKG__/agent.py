"""Starter agent built on the Claude Agent SDK.

Run with: uv run __NAME__ "your prompt"
Needs ANTHROPIC_API_KEY in the environment (or in a .env file).
"""

import asyncio
import os
import sys

from claude_agent_sdk import AssistantMessage, ClaudeAgentOptions, ResultMessage, TextBlock, query
from dotenv import load_dotenv

DEFAULT_MODEL = "claude-opus-5-5"
SYSTEM_PROMPT = "You are a helpful assistant for the __NAME__ project."


def build_options() -> ClaudeAgentOptions:
    return ClaudeAgentOptions(
        model=os.environ.get("__ENV_PREFIX___MODEL", DEFAULT_MODEL),
        system_prompt=SYSTEM_PROMPT,
        # Read-only by default. Add "Write", "Edit", "Bash" deliberately when the agent needs them.
        allowed_tools=["Read", "Grep", "Glob"],
        max_turns=10,
    )


async def run(prompt: str) -> None:
    async for message in query(prompt=prompt, options=build_options()):
        if isinstance(message, AssistantMessage):
            for block in message.content:
                if isinstance(block, TextBlock):
                    print(block.text)
        elif isinstance(message, ResultMessage) and message.is_error:
            print(f"agent stopped with an error: {message.subtype}", file=sys.stderr)


def main() -> None:
    load_dotenv()
    prompt = " ".join(sys.argv[1:]) or "Say hello and list the files in the current directory."
    asyncio.run(run(prompt))
