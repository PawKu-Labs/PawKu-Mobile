from PIL import Image, ImageOps
import os

SRC = "assets/icon/pawku-nobg.png"   # ganti sesuai logo Anda
RES = "android/app/src/main/res"

SIZES = {
    "drawable-mdpi": 24,
    "drawable-hdpi": 36,
    "drawable-xhdpi": 48,
    "drawable-xxhdpi": 72,
    "drawable-xxxhdpi": 96,
}

img = Image.open(SRC).convert("RGBA")

# Gabungkan dengan latar putih, lalu ambil tingkat kegelapan
bg = Image.new("RGBA", img.size, (255, 255, 255, 255))
bg.alpha_composite(img)
gray = bg.convert("L")

# Hitam -> opaque (bentuk), putih -> transparan (latar)
alpha = ImageOps.invert(gray)

# Pertegas agar tepi tidak abu-abu pucat
alpha = alpha.point(lambda p: 0 if p < 40 else min(255, int(p * 1.3)))

white = Image.new("RGBA", img.size, (255, 255, 255, 0))
white.putalpha(alpha)

# Potong area kosong di sekeliling, lalu jadikan persegi dengan sedikit margin
bbox = white.getbbox()
if bbox:
    white = white.crop(bbox)
side = max(white.size)
canvas = Image.new("RGBA", (side, side), (255, 255, 255, 0))
canvas.paste(white, ((side - white.width) // 2, (side - white.height) // 2))

for folder, size in SIZES.items():
    out_dir = os.path.join(RES, folder)
    os.makedirs(out_dir, exist_ok=True)
    pad = max(1, size // 12)
    inner = canvas.resize((size - 2 * pad, size - 2 * pad), Image.LANCZOS)
    final = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    final.paste(inner, (pad, pad))
    final.save(os.path.join(out_dir, "ic_notification.png"))
    print("dibuat:", out_dir)