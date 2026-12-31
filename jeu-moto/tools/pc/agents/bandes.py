# bandes reflechissantes de l'uniforme (poitrine, dos, manches, chevilles), dessinees dans le patron de la texture pol_color.png
from PIL import Image, ImageDraw
im = Image.new('L', (2048, 1024), 0); d = ImageDraw.Draw(im)      # patron 1024x1024 a gauche
for x0, y0, x1, y1 in [(332, 612, 692, 636), (362, 142, 656, 166), (12, 716, 250, 738), (776, 716, 1012, 738), (0, 352, 308, 372), (742, 352, 1024, 372)]:
    d.rectangle((x0, y0, x1, y1), fill=255)
    for x in range(x0, x1, 6): d.line((x, y0, x + 12, y1), fill=205)      # trame en losange
im.resize((1024, 512), Image.LANCZOS).save('models/peds/pol_refl.png')
