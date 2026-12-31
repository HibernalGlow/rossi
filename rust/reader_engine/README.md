# Rossi reader engine

The optional `super-resolution` feature exposes `BookHandle::enhancement_input`
and `super_resolution::enhance` to native hosts. A full-resolution frame may
be shared by reference. A cache miss uses the book's original page bytes
without advancing the display epoch or replacing Rosier's viewport.

The windcore API in `../src/api/mimage_onnx.rs` and this engine compile the
same private `mimage_onnx/inference.rs` and `mimage_onnx/tiles.rs` sources.
Keep model resolution, ONNX providers, tile overlap, blending and session
eviction there. The engine adapter in `src/super_resolution.rs` handles RGBA,
optional RealPLKSR before scaling, height-based MangaJaNai selection and a
48 MP output ceiling. Hosts supply the installed model directory and a
cancellation predicate checked between tiles. The host owns presentation,
the prefetch window and any derived textures. No Flutter bridge is needed.
