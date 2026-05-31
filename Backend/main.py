from fastapi import FastAPI, File, UploadFile
from fastapi.responses import JSONResponse
from PIL import Image
from io import BytesIO
import json
import asyncio
from google import genai
from google.genai import types

# ======================
# !!! KENDİ API ANAHTARINI BURAYA YAZ !!!
# ======================
API_KEY = "AIzaSyD3wgfxPq2oA3iWXEXXX2tW7pj4ZNUrMUs"  # Bunu kendi yeni anahtarınla değiştir

client = genai.Client(api_key=API_KEY)
app = FastAPI()

@app.get("/")
async def home():
    print("🏠 Ana sayfa çağrıldı")
    return {"durum": "aktif"}

@app.post("/tahmin-et/")
async def tahmin_et(file: UploadFile = File(...)):
    print(f"📸 İstek geldi: {file.filename}")

    try:
        contents = await file.read()
        image = Image.open(BytesIO(contents)).convert("RGB")
        image.thumbnail((1024, 1024))

        prompt = """
        Sen bir diyetisyen ve yapay zeka görsel analiz uzmanısın.
        Fotoğrafta gördüğün TÜM yiyecek ve içecekleri tek tek listele.
        Her bir besin için şu bilgileri JSON formatında bir dizi olarak döndür:
        [
          {
            "besin": "örnek: adana kebap",
            "tahmini_gramaj": 200,
            "kalori": 450
          },
          {
            "besin": "örnek: ayran",
            "tahmini_gramaj": 200,
            "kalori": 80
          }
        ]
        Sadece JSON dizisini döndür, başka metin yazma. Emin değilsen en mantıklı tahmini yap.
        """

        print("🤖 Gemini 2.5 Flash'a istek atılıyor...")

        response = await asyncio.to_thread(
            lambda: client.models.generate_content(
                model="gemini-2.5-flash",
                contents=[prompt, image],
                config=types.GenerateContentConfig(
                    response_mime_type="application/json",
                    temperature=0.2
                )
            )
        )

        data = json.loads(response.text)

        if not isinstance(data, list):
            raise ValueError("Gemini bir dizi döndürmedi, veri: " + str(data))

        sonuclar = []
        toplam_kalori = 0

        for item in data:
            besin_adi = item.get("besin", "Bilinmeyen")
            gram = item.get("tahmini_gramaj", 0)
            kalori = item.get("kalori", 0)
            kosu_dk = round(kalori / 13.3, 1)
            sonuclar.append({
                "besin": f"{besin_adi} (~{gram}g)",
                "kalori": kalori,
                "kosu_dk": kosu_dk
            })
            toplam_kalori += kalori

        toplam_kosu_dk = round(toplam_kalori / 13.3, 1)

        print(f"✅ Başarılı: {len(sonuclar)} adet besin, toplam kalori: {toplam_kalori}")

        return {
            "success": True,
            "sonuclar": sonuclar,
            "toplam_kalori": toplam_kalori,
            "toplam_kosu_dk": toplam_kosu_dk
        }

    except json.JSONDecodeError as e:
        print(f"❌ JSON hatası: {str(e)}")
        return JSONResponse(status_code=500, content={"hata": "JSON ayrıştırma hatası", "detay": str(e)})
    except Exception as e:
        print(f"❌ Genel hata: {str(e)}")
        return JSONResponse(status_code=500, content={"hata": str(e)})

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)