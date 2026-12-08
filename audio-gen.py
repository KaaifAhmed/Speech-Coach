import pyttsx3
import base64
import json
import io

engine = pyttsx3.init()
engine.save_to_file("I is going outside with a walk", "hi.wav")
engine.runAndWait()

with open("hi.wav", "rb") as f:
    audio_base64 = base64.b64encode(f.read()).decode()

# print(json.dumps({"audio": audio_base64}))