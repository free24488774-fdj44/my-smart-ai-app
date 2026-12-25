import base64
import binascii
import os
import re
from typing import Optional

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from google import genai
from google.genai import errors as genai_errors
from google.genai import types
from pydantic import BaseModel, Field

load_dotenv()

MODEL_NAME = os.environ.get("GEMINI_MODEL", "gemini-2.5-flash")
MAX_IMAGE_BYTES = 3 * 1024 * 1024  # Keeps decoded payload well within Vercel's 4.5 MB request limit

DATA_URL_RE = re.compile(r"^data:([^;,]+);base64,(.+)$", re.DOTALL | re.IGNORECASE)

app = FastAPI(title="Gemini Chat API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class ChatRequest(BaseModel):
    message: str = Field(default="", description="User prompt text")
    image: Optional[str] = Field(
        default=None,
        description="Optional base64-encoded image string (raw or data URL)",
    )
    image_mime_type: Optional[str] = Field(
        default=None,
        description="Optional MIME type when image is raw base64 (e.g. image/jpeg, image/png)",
    )


class ChatResponse(BaseModel):
    reply: str


def _detect_image_mime_type(data: bytes) -> str:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith((b"GIF87a", b"GIF89a")):
        return "image/gif"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return "image/jpeg"


def _decode_image(image_value: str, provided_mime: Optional[str]) -> tuple[bytes, str]:
    raw = image_value.strip()
    mime_type = provided_mime.strip().lower() if provided_mime else None

    match = DATA_URL_RE.match(raw)
    if match:
        if not mime_type:
            mime_type = match.group(1).strip().lower()
        raw = match.group(2)

    # Remove whitespace/newlines that some base64 encoders insert
    raw = re.sub(r"\s+", "", raw)

    try:
        image_bytes = base64.b64decode(raw, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise HTTPException(status_code=400, detail="Invalid base64 image data.") from exc

    if not image_bytes:
        raise HTTPException(status_code=400, detail="Decoded image data is empty.")

    if len(image_bytes) > MAX_IMAGE_BYTES:
        raise HTTPException(
            status_code=413,
            detail="Image is too large. Please upload a smaller image (max 3 MB decoded).",
        )

    if not mime_type or not mime_type.startswith("image/"):
        mime_type = _detect_image_mime_type(image_bytes)

    return image_bytes, mime_type


def _get_client() -> genai.Client:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        raise HTTPException(
            status_code=500,
            detail="GEMINI_API_KEY environment variable is not configured on the server.",
        )
    return genai.Client(api_key=api_key)


@app.get("/")
def root() -> dict[str, str]:
    return {"status": "ok", "service": "gemini-chat-backend", "health": "/health"}


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/chat", response_model=ChatResponse)
def chat(payload: ChatRequest) -> ChatResponse:
    message = payload.message.strip()
    has_image = bool(payload.image and payload.image.strip())

    if not message and not has_image:
        raise HTTPException(
            status_code=400,
            detail="Request must include a non-empty 'message' or an 'image'.",
        )

    contents: list[types.Part | str] = []

    if has_image and payload.image is not None:
        image_bytes, mime_type = _decode_image(payload.image, payload.image_mime_type)
        contents.append(types.Part.from_bytes(data=image_bytes, mime_type=mime_type))

    if message:
        contents.append(message)
    else:
        contents.append("Describe this image.")

    client = _get_client()

    try:
        response = client.models.generate_content(
            model=MODEL_NAME,
            contents=contents,
        )
    except genai_errors.APIError as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Gemini API error: {exc.message or str(exc)}",
        ) from exc
    except Exception as exc:
        raise HTTPException(
            status_code=500,
            detail=f"Failed to generate response: {exc}",
        ) from exc

    reply_text = (response.text or "").strip()
    if not reply_text:
        reply_text = "I couldn't generate a text response for that prompt."

    return ChatResponse(reply=reply_text)
