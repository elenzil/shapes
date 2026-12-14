"""Tiny pure-stdlib 24-bit BMP image helper."""
import struct, sys

class Img:
    def __init__(self, w, h, data=None):
        self.w, self.h = w, h
        self.px = data if data is not None else bytearray(w * h * 3)  # RGB rows top-down

    @staticmethod
    def load(path):
        b = open(path, 'rb').read()
        off = struct.unpack_from('<I', b, 10)[0]
        w, h = struct.unpack_from('<ii', b, 18)
        bpp = struct.unpack_from('<H', b, 28)[0]
        bypp = bpp // 8
        top_down = h < 0
        h = abs(h)
        stride = (w * bypp + 3) & ~3
        im = Img(w, h)
        for r in range(h):
            src = off + (r if top_down else h - 1 - r) * stride
            row = b[src:src + w * bypp]
            dst = r * w * 3
            if bypp == 3:
                im.px[dst:dst + w * 3] = row
                # BGR->RGB
                im.px[dst:dst + w * 3:3], im.px[dst + 2:dst + w * 3:3] = row[2::3], row[0::3]
            else:
                im.px[dst:dst + w * 3:3] = row[2::bypp]
                im.px[dst + 1:dst + w * 3:3] = row[1::bypp]
                im.px[dst + 2:dst + w * 3:3] = row[0::bypp]
        return im

    def save(self, path):
        stride = (self.w * 3 + 3) & ~3
        pad = b'\0' * (stride - self.w * 3)
        out = bytearray()
        out += b'BM' + struct.pack('<IHHI', 54 + stride * self.h, 0, 0, 54)
        out += struct.pack('<IiiHHIIiiII', 40, self.w, -self.h, 1, 24, 0, stride * self.h, 2835, 2835, 0, 0)
        for r in range(self.h):
            row = self.px[r * self.w * 3:(r + 1) * self.w * 3]
            bgr = bytearray(row)
            bgr[0::3], bgr[2::3] = row[2::3], row[0::3]
            out += bgr + pad
        open(path, 'wb').write(out)

    def get(self, x, y):
        i = (y * self.w + x) * 3
        return self.px[i], self.px[i + 1], self.px[i + 2]

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 3
            self.px[i:i + 3] = bytes(c)

    def crop(self, x0, y0, x1, y1):
        im = Img(x1 - x0, y1 - y0)
        for r in range(y0, y1):
            im.px[(r - y0) * im.w * 3:(r - y0 + 1) * im.w * 3] = self.px[(r * self.w + x0) * 3:(r * self.w + x1) * 3]
        return im

    def scaled(self, k):
        """integer nearest-neighbour upscale"""
        im = Img(self.w * k, self.h * k)
        for r in range(self.h):
            row = self.px[r * self.w * 3:(r + 1) * self.w * 3]
            big = bytearray()
            for x in range(self.w):
                big += row[x * 3:x * 3 + 3] * k
            for j in range(k):
                im.px[(r * k + j) * im.w * 3:(r * k + j + 1) * im.w * 3] = big
        return im

    def grid(self, step, ox=0, oy=0, scale=1, color=(255, 0, 0), every_label=None):
        """draw grid lines every `step` source px; ox/oy = source coords of top-left; scale = display scale"""
        for gx in range(((ox + step - 1) // step) * step, ox + self.w // scale, step):
            X = (gx - ox) * scale
            for y in range(0, self.h, 2):
                self.set(X, y, color)
        for gy in range(((oy + step - 1) // step) * step, oy + self.h // scale, step):
            Y = (gy - oy) * scale
            for x in range(0, self.w, 2):
                self.set(x, Y, color)
