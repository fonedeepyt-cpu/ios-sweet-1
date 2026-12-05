# Brief: PosterBoard black wallpaper (read-only research, answer in under 60 lines)

Context: iOS 16.7 userland on a non-Apple GPU (Qualcomm Adreno 618, A6xx). A custom kernel IOSurface
implementation lets the GPU use an IOSurface directly only if it has 4-byte pixels and rows that are a multiple of
64 bytes. SpringBoard creates a 525x1137 IOSurface of pixel format 'RGhA' (kCVPixelFormatType_64RGBAHalf,
8 bytes/pixel) with bytesPerRow 4208 (= 525*8 rounded to 16). It is refused and never drawn. The iOS 16 lock
screen wallpapers (PosterBoard, Collections posters) are black.

Answer with sources (URL + file/line where possible); mark anything unsourced as a guess:
1. Adreno A6xx linear (untiled) pitch alignment for 8-byte-per-pixel formats (R16G16B16A16_FLOAT), as a texture
   (A6XX_TEX_CONST pitch) and as a render target (RB_MRT_PITCH). Mesa src/freedreno/fdl/fd6_layout.c and
   registers/adreno/a6xx.xml: is the minimum 64 bytes, 128 bytes, or 64 pixels? Quote the rule.
2. IOSurface semantics: may the IOSurface kernel side return a larger bytesPerRow than the client asked for in
   kIOSurfaceBytesPerRow, and do clients (CoreAnimation, CoreImage) read IOSurfaceGetBytesPerRow afterwards rather
   than assume their own value? Any Apple doc or header text on kIOSurfaceBytesPerRow being a minimum.
3. What in SpringBoard / PosterBoard on iOS 16 makes a 0.7x-scale 'RGhA' (half-float, extended range) surface:
   wallpaper snapshot, PRRenderer, PUWallpaper, colour/luminance analysis, or the lock-screen poster snapshot?
   Any public write-ups on iOS 16 PosterBoard rendering pipeline (PosterKit, PRSPosterSnapshot, CollectionsPoster).
Do not edit any file.
