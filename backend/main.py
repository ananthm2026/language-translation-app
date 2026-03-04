import os
import logging
from fastapi import FastAPI, UploadFile, File, Form, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import shutil

from services.sarvam_client import translate_speech_to_text, translate_text
from services.gemini_client import rewrite_text_tone

logging.basicConfig(level=logging.INFO)

app = FastAPI(title="Voice Translation Backend")

# Enable CORS for frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

class TranslationRequest(BaseModel):
    text: str
    target_language: str

class RewriteRequest(BaseModel):
    text: str
    tone: str
    user_override: str | None = None

@app.post("/api/translate-audio")
async def handle_audio_translation(file: UploadFile = File(...)):
    """
    Receives audio in local language, translates to English using Sarvam.
    Sarvam supports webm, wav, mp3, ogg, flac, m4a, etc. natively.
    """
    logger = logging.getLogger(__name__)
    original_filename = file.filename or "recording.webm"
    # Use the uploaded content_type, defaulting to webm for browser recordings
    content_type = file.content_type or "audio/webm"
    # application/octet-stream is generic — map to audio/webm for browser recordings
    if content_type == "application/octet-stream":
        if original_filename.endswith(".webm"):
            content_type = "audio/webm"
        elif original_filename.endswith(".wav"):
            content_type = "audio/wav"
        elif original_filename.endswith(".mp3"):
            content_type = "audio/mpeg"
        elif original_filename.endswith(".m4a"):
            content_type = "audio/x-m4a"
        else:
            content_type = "audio/webm"  # safe default for Chrome

    logger.info(f"Received audio: filename={original_filename}, resolved content_type={content_type}")

    temp_path = f"temp_{original_filename}"
    try:
        with open(temp_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)

        english_transcript = translate_speech_to_text(temp_path, content_type=content_type)
        return {"transcript": english_transcript}
    except Exception as e:
        logger.error(f"translate-audio error: {e}")
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        if os.path.exists(temp_path):
            os.remove(temp_path)

@app.post("/api/rewrite-tone")
async def handle_tone_rewrite(request: RewriteRequest):
    """
    Rewrites the english text with Google Gemini based on the selected tone.
    """
    try:
        rewritten_text = rewrite_text_tone(
            text=request.text,
            tone_option=request.tone,
            user_override=request.user_override
        )
        return {"rewritten_text": rewritten_text}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/api/translate-text")
async def handle_text_translation(request: TranslationRequest):
    """
    Translates English text back to native language.
    """
    try:
         # Hardcoding hi-IN for native language example, but could be passed dynamically
        native_translation = translate_text(
            text=request.text, 
            source_language="en-IN", 
            target_language=request.target_language
        )
        return {"translated_text": native_translation}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
