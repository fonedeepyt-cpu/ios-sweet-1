# Brief for opencode (read-only research; answer in under 60 lines, sources with URL + file/line)

Context: Apple Metal shaders translated to NIR/ir3 on Adreno 618 (A6xx) through Mesa 25.0.7 gallium freedreno.
Metal binds `device` (read/write) buffers at any 4-byte-aligned offset. Our translation maps them to SSBOs and refuses a
bind whose offset is not a multiple of 64 bytes (the A6xx SSBO/IBO base alignment we assumed), so CoreAnimation's
widget shaders (vertex shaders reading vertex data from a `device` buffer at offsets like 5124) are never drawn.

Questions:
1. What is the real A6xx base-address alignment for an SSBO/IBO descriptor (and for a UBO / constant buffer)? Quote
   turnip (src/freedreno/vulkan) minStorageBufferOffsetAlignment / minUniformBufferOffsetAlignment and the a6xx.xml
   register fields for the IBO/descriptor base (A6XX_TEX_CONST / A6XX_IBO base address low bits).
2. Does ir3 on A6xx support global memory loads/stores (ldg/stg, nir load_global/store_global with 64-bit addresses)?
   Which Mesa drivers use it (turnip bufferDeviceAddress)? Could a `device` buffer be lowered to base address + byte
   offset with no alignment requirement? Cost vs SSBO access?
3. How do turnip or freedreno handle an SSBO bound at an unaligned offset (e.g. lowering that adds the remainder of
   the offset to every access: nir pass names, "ssbo_offset", "buffer_offset" in ir3/turnip/zink)?
Do not edit files.
