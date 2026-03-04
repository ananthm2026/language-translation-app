import os
import requests
import logging
from dotenv import load_dotenv

load_dotenv()

logger = logging.getLogger(__name__)

SARVAM_API_KEY = os.getenv("SARVAM_API_KEY")

def translate_speech_to_text(audio_file_path: str, content_type: str = "audio/wav") -> str:
    """
    Calls Sarvam AI's speech-to-text-translate API.
    content_type must be one of the MIME types Sarvam accepts.
    """
    if not SARVAM_API_KEY:
        raise Exception("SARVAM_API_KEY is not set")
    
    url = "https://api.sarvam.ai/speech-to-text-translate"
    
    headers = {
        "api-subscription-key": SARVAM_API_KEY,
    }
    
    filename = os.path.basename(audio_file_path)
    logger.info(f"Sending audio to Sarvam: file={filename}, content_type={content_type}")

    with open(audio_file_path, "rb") as f:
        # Explicitly set (filename, fileobj, content_type) so Sarvam doesn't receive None
        files = {"file": (filename, f, content_type)}
        data = {
            "model": "saaras:v2.5",
            "prompt": ""
        }
        response = requests.post(url, headers=headers, files=files, data=data)
    
    logger.info(f"Sarvam STT response: status={response.status_code}, body={response.text[:300]}")
    if response.status_code == 200:
        return response.json().get("transcript", "")
    else:
        raise Exception(f"Sarvam API Error: {response.status_code} - {response.text}")

def translate_text(text: str, source_language: str, target_language: str) -> str:
    """
    Calls Sarvam AI's translate API.
    """
    if not SARVAM_API_KEY:
        raise Exception("SARVAM_API_KEY is not set")
        
    url = "https://api.sarvam.ai/translate"
    
    payload = {
        "input": text,
        "source_language_code": source_language,
        "target_language_code": target_language,
        "speaker_gender": "Male",
        "mode": "formal",
        "model": "mayura:v1",
        "enable_preprocessing": True
    }
    headers = {
        "api-subscription-key": SARVAM_API_KEY,
        "Content-Type": "application/json"
    }

    logger.info(f"Sarvam translate request: src={source_language}, tgt={target_language}, text='{text[:80]}'")
    response = requests.post(url, json=payload, headers=headers)
    logger.info(f"Sarvam translate response: status={response.status_code}, body={response.text[:300]}")

    if response.status_code == 200:
        data = response.json()
        # Sarvam /translate endpoint returns key "translated_text"
        if "translated_text" in data:
            return data["translated_text"]
        elif "translations" in data:
            result = data["translations"]
            return result[0] if isinstance(result, list) else result
        elif "translation" in data:
            return data["translation"]
        else:
            raise Exception(f"Unexpected Sarvam response format: {data}")
    else:
        raise Exception(f"Sarvam API Error: {response.status_code} - {response.text}")
