from PIL import Image

def soft_clean(input_path, output_path):
    img = Image.open(input_path).convert("RGBA")
    width, height = img.size
    pixels = img.load()
    
    # المنطقة المحددة تحت وحول الكرة (بناءً على الصورة التوضيحية)
    left = int(width * 0.35)
    right = int(width * 0.65)
    top = int(height * 0.20)
    bottom = int(height * 0.50)
    
    for y in range(top, bottom):
        for x in range(left, right):
            r, g, b, a = pixels[x, y]
            # إذا كان البكسل مائلاً للبياض (الشوائب البيضاء الساطعة)
            # سنقوم بمسحه إذا كان مجموع الألوان عالياً جداً
            if r > 140 and g > 140 and b > 140 and a > 0:
                # التحقق من أن اللون ليس أزرقاً (جزء من الكرة)
                if not (b > r + 30): 
                    pixels[x, y] = (0, 0, 0, 0) 
    
    img.save(output_path)
    print(f"Success! Final clean logo saved to {output_path}")

if __name__ == "__main__":
    soft_clean(r"assets\images\logo_ultra_clean.png", 
               r"assets\images\logo_final_perfect.png")
