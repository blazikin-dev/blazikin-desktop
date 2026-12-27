"""Fit close-up head motion to the forward-facing Wave idle body."""
import numpy as np
from PIL import Image

# Reference cheek width relative to Wave, plus the neutral chin location.
_FITS = {
    "LookUp": (0.652, 320, 271),
    "LookUpLeft": (0.633, 320, 282),
    "LookUpRight": (0.631, 319, 270),
}


def compose(name, im, base):
    scale, cx, cy = _FITS[name]
    # The first dark line below the cream muzzle is the jaw contour.
    # Take the median across the center to reject collar highlights and VP9 noise.
    green = np.asarray(im)[:, :, 1]
    top = cy - 18
    region = green[top:cy+12, cx-18:cx+19]
    edge = region < 125
    chin = top + np.median(np.argmax(edge[:, edge.any(axis=0)], axis=0))
    if not cy-17 <= chin <= cy+9:
        raise ValueError(f"{name}: lost chin at {chin}")
    # Align the chin to the top of the tie. Preserve the ear/eye motion.
    patch = im.transform(base.size, Image.Transform.AFFINE,
                         (1/scale, 0, cx-314.5/scale, 0, 1/scale, chin-207/scale),
                         Image.Resampling.BICUBIC)
    y, x = np.ogrid[:base.height, :base.width]
    dx = np.abs(x-314.5)
    # Curve along the underside of the jaw. Keep all of the original collar
    # and exclude the separate tail visible at the right edge of the close-up.
    # Discard the old cheek outlines outside the collar. On the right the
    # close-up tail is a separate opaque island beside the head.
    pixels = np.array(patch)
    for row in range(145, 208):
        gaps = np.flatnonzero(pixels[row, 330:, 3] < 24)
        if gaps.size:
            pixels[row, 331+gaps[0]:] = 0
    # Remove the neutral cheeks but retain the tail behind the moving fur.
    body = np.array(base)
    body[(y < 198) & (dx > 35) & ~((x >= 371) & (y >= 190))] = 0
    body[(y >= 198) & (y < 205) & (dx > 38) & (x < 371)] = 0
    line = 203 + np.clip((dx-23)*0.4, 0, 4)
    mask = Image.fromarray(np.uint8(np.clip((line-y+1)/2, 0, 1)*255))
    layer = Image.fromarray(pixels)
    body = Image.fromarray(body)
    # Clear the face behind the ears and the sides of the active head.
    background = np.array(body)
    background[:188] = 0
    merged = Image.alpha_composite(Image.fromarray(background), layer)
    return Image.composite(merged, body, mask)
