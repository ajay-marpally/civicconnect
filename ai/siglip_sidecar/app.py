"""SigLIP image-embedding sidecar.

POST /embed
  { "image_url": "https://..." }  OR  { "image_b64": "<base64>" }
returns
  { "embedding": [768 floats], "model": "google/siglip-base-patch16-224" }

Used by the detect_duplicates Edge Function to store & compare civic-issue images
in pgvector.
"""
from __future__ import annotations

import base64
import io
import os
from typing import Optional

import httpx
import torch
from fastapi import FastAPI, HTTPException
from PIL import Image
from pydantic import BaseModel
from transformers import AutoModel, AutoProcessor

MODEL_NAME = os.environ.get("MODEL_NAME", "google/siglip-base-patch16-224")
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"

app = FastAPI(title="CivicConnect SigLIP sidecar")

_processor = None
_model = None


def _load_model():
    global _processor, _model
    if _model is None:
        _processor = AutoProcessor.from_pretrained(MODEL_NAME)
        _model = AutoModel.from_pretrained(MODEL_NAME).to(DEVICE).eval()
    return _processor, _model


@app.on_event("startup")
def _warmup():
    _load_model()


class EmbedRequest(BaseModel):
    image_url: Optional[str] = None
    image_b64: Optional[str] = None


class EmbedResponse(BaseModel):
    embedding: list[float]
    model: str


async def _fetch_image(req: EmbedRequest) -> Image.Image:
    if req.image_b64:
        return Image.open(io.BytesIO(base64.b64decode(req.image_b64))).convert("RGB")
    if req.image_url:
        async with httpx.AsyncClient(timeout=15.0) as client:
            r = await client.get(req.image_url)
            r.raise_for_status()
        return Image.open(io.BytesIO(r.content)).convert("RGB")
    raise HTTPException(400, "provide image_url or image_b64")


@app.post("/embed", response_model=EmbedResponse)
async def embed(req: EmbedRequest):
    processor, model = _load_model()
    image = await _fetch_image(req)
    inputs = processor(images=image, return_tensors="pt").to(DEVICE)
    with torch.no_grad():
        features = model.get_image_features(**inputs)
    features = torch.nn.functional.normalize(features, dim=-1)
    return EmbedResponse(embedding=features[0].cpu().tolist(), model=MODEL_NAME)


@app.get("/health")
def health():
    return {"ok": True, "model": MODEL_NAME, "device": DEVICE}
