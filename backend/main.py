import os
import json
from fastapi import FastAPI, UploadFile, File, Form, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Optional
import google.generativeai as genai
from dotenv import load_dotenv

load_dotenv()

# Initialize FastAPI App
app = FastAPI(
    title="CropXpert AI Microservices",
    description="Backend API for CropXpert plant diagnostics and smart chatbot.",
    version="1.0.0"
)

# Allow CORS for mobile app and web portal integration
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Configure Gemini (Ensure GEMINI_API_KEY is in your environment or .env)
api_key = os.environ.get("GEMINI_API_KEY", "")
if api_key:
    genai.configure(api_key=api_key)
    # Using the newer pro model, could use gemini-1.5-flash for speed
    model = genai.GenerativeModel('gemini-1.5-flash')
else:
    model = None

# --- Models ---
class ChatMessage(BaseModel):
    role: str # 'user' or 'model'
    text: str

class ChatRequest(BaseModel):
    messages: List[ChatMessage]
    sensor_context: Optional[dict] = None
    language: str = 'en'

# --- Endpoints ---

@app.get("/")
def read_root():
    return {"status": "online", "service": "CropXpert AI Gateway"}

@app.post("/diagnose")
async def analyze_crop(image: UploadFile = File(...)):
    """
    Analyzes a crop image for diseases using a custom CNN or Vision Model.
    In this MVP, we simulate the CNN response or proxy to a Vision API.
    """
    if not image.filename:
        raise HTTPException(status_code=400, detail="No image provided")
        
    # TODO: In production, load custom TensorFlow/PyTorch model here.
    # img_data = await image.read()
    # tensor = preprocess_image(img_data)
    # prediction = cnn_model.predict(tensor)
    
    # Returning a mock structured response matching the Flutter app's expectations
    return {
        "disease": "Early Blight (Simulated from Server)",
        "confidence": 92.5,
        "alert_level": "yellow",
        "treatment_steps": [
            "Remove affected lower leaves immediately.",
            "Apply a copper-based fungicide to prevent spread.",
            "Ensure proper spacing for air circulation."
        ]
    }

@app.post("/chat")
async def chat_with_expert(request: ChatRequest):
    """
    Acts as an agricultural expert, using sensor data for context.
    Proxies requests securely to Gemini to keep API keys hidden from the mobile app.
    """
    if not model:
        # Fallback if no API key is provided on the server
        return {"reply": f"Hello! (Server offline mode). You said: {request.messages[-1].text}"}
        
    try:
        # 1. Build System Context
        context_prompt = (
            f"You are CropXpert, a helpful agricultural AI assistant. "
            f"Respond concisely in {request.language}. "
        )
        
        if request.sensor_context:
            context_prompt += (
                f"\nContext: User's field currently has Soil Moisture: {request.sensor_context.get('moisture', 'N/A')}%, "
                f"Temperature: {request.sensor_context.get('temp', 'N/A')}°C."
            )
            
        # 2. Format history for Gemini API
        contents = []
        for msg in request.messages:
            contents.append({
                "role": "model" if msg.role == "ai" else "user",
                "parts": [{"text": msg.text}]
            })
            
        # Inject system prompt into the first message
        if contents and contents[0]["role"] == "user":
            contents[0]["parts"][0]["text"] = f"[{context_prompt}]\n\n{contents[0]['parts'][0]['text']}"
            
        # 3. Call API
        response = model.generate_content(contents)
        
        return {"reply": response.text}
        
    except Exception as e:
        print(f"Chat Error: {e}")
        raise HTTPException(status_code=500, detail="AI service temporarily unavailable")

if __name__ == "__main__":
    import uvicorn
    # Run the server on port 8000
    uvicorn.run(app, host="0.0.0.0", port=8000)
