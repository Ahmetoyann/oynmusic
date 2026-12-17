import os
import subprocess
import ollama

MODEL_ADI = "qwen2.5-coder:3b"  # İleride daha zeki olsun dersen qwen2.5-coder:7b yapabilirsin

# --- ASİSTANIN KULLANABİLECEĞİ ARAÇLAR (TOOLS) ---

def klasor_listele(dizin: str = ".") -> str:
    """Belirtilen klasördeki dosya ve klasörleri listeler."""
    try:
        ogeler = os.listdir(dizin)
        return "\n".join(ogeler) if ogeler else "Klasör boş."
    except Exception as e:
        return f"Hata: {e}"

def dosya_oku(dosya_yolu: str) -> str:
    """Belirtilen dosyanın içeriğini okur."""
    try:
        with open(dosya_yolu, "r", encoding="utf-8") as f:
            return f.read()
    except Exception as e:
        return f"Dosya okuma hatası: {e}"

def dosya_yaz(dosya_yolu: str, icerik: str) -> str:
    """Belirtilen yola dosya oluşturur veya mevcut dosyanın üzerine yazar."""
    onay = input(f"\n[ONAY] '{dosya_yolu}' dosyası oluşturulsun/değiştirilsin mi? (e/h): ").strip().lower()
    if onay != "e":
        return "Kullanıcı dosya yazma işlemini iptal etti."
    try:
        dizin = os.path.dirname(dosya_yolu)
        if dizin:
            os.makedirs(dizin, exist_ok=True)
        with open(dosya_yolu, "w", encoding="utf-8") as f:
            f.write(icerik)
        return f"'{dosya_yolu}' başarıyla kaydedildi."
    except Exception as e:
        return f"Dosya yazma hatası: {e}"

def komut_calistir(komut: str) -> str:
    """Windows terminalinde komut (test, git, python vb.) çalıştırır."""
    onay = input(f"\n[ONAY] Terminal komutu çalıştırılsın mı? -> '{komut}' (e/h): ").strip().lower()
    if onay != "e":
        return "Kullanıcı komut çalıştırmayı iptal etti."
    try:
        sonuc = subprocess.run(komut, shell=True, text=True, capture_output=True, encoding="utf-8", errors="replace")
        cikti = f"STDOUT:\n{sonuc.stdout}\nSTDERR:\n{sonuc.stderr}".strip()
        return cikti if cikti else "Komut çıktı vermeden başarıyla tamamlandı."
    except Exception as e:
        return f"Çalıştırma hatası: {e}"

# Python fonksiyonlarını isimleriyle eşleştirdiğimiz sözlük
ARACLAR = {
    "klasor_listele": klasor_listele,
    "dosya_oku": dosya_oku,
    "dosya_yaz": dosya_yaz,
    "komut_calistir": komut_calistir,
}

# --- ANA DÖNGÜ (AGENT MANTIĞI) ---

def main():
    print(f"=== Otonom Yerel Kod Asistanı ({MODEL_ADI}) ===")
    print("Örnek: 'main.py oluştur', 'test.py dosyasını incele', 'projedeki dosyaları listele ve çalıştır'")
    print("Çıkmak için 'q' yazabilirsin.\n")

    gecmis = [
        {
            "role": "system",
            "content": (
                "Sen Windows'ta çalışan uzman bir yazılım geliştirme ve terminal asistanısın. "
                "Kullanıcının istediği kodlama, dosya inceleme, hata ayıklama ve test etme görevlerini "
                "sana verilen araçları (klasor_listele, dosya_oku, dosya_yaz, komut_calistir) kullanarak adım adım çöz. "
                "Türkçe ve net cevap ver. Bir dosya yazdıktan veya değiştirdikten sonra kullanıcı test etmeni isterse komut_calistir ile test et."
            ),
        }
    ]

    while True:
        istek = input(f"\n({os.getcwd()}) Sen > ").strip()
        if not istek:
            continue
        if istek.lower() in ["q", "exit", "çıkış"]:
            print("Görüşürüz!")
            break

        gecmis.append({"role": "user", "content": istek})

        # Modelin birden fazla aracı peş peşe kullanabilmesi için döngü (Agent Loop)
        while True:
            print("Düşünüyorum...")
            yanit = ollama.chat(
                model=MODEL_ADI,
                messages=gecmis,
                tools=[klasor_listele, dosya_oku, dosya_yaz, komut_calistir],
                keep_alive="1h",
            )

            mesaj = yanit["message"]
            gecmis.append(mesaj)

            # Model bir araç çağırmak istemiyorsa doğrudan cevabını yazdır ve kullanıcıdan yeni girdi bekle
            if not mesaj.get("tool_calls"):
                print(f"\nAsistan > {mesaj.get('content', '')}")
                break

            # Model araç çağırmak istiyorsa sırayla çalıştırıp sonucunu modele geri ver
            for cagri in mesaj["tool_calls"]:
                fonksiyon_adi = cagri["function"]["name"]
                argumanlar = cagri["function"]["arguments"]
                print(f"  [Araç Çağrılıyor] {fonksiyon_adi}({argumanlar})")

                if fonksiyon_adi in ARACLAR:
                    sonuc = ARACLAR[fonksiyon_adi](**argumanlar)
                else:
                    sonuc = f"Bilinmeyen araç: {fonksiyon_adi}"

                gecmis.append({
                    "role": "tool",
                    "name": fonksiyon_adi,
                    "content": str(sonuc),
                })

if __name__ == "__main__":
    main()