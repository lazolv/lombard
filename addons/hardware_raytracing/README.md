# Hardware ray tracing

This Godot 4.7 Forward+ compositor adds hardware ray-traced global illumination
and reflections. It activates only when the selected rendering device supports
ray-tracing pipelines; otherwise the game keeps its standard Forward+ renderer.

The game uses the add-on's half-resolution quality mode. Scene geometry and
material properties are captured from visible mesh instances and refreshed as
the scene changes. Imported texture details and skinned mesh animation are not
included in the ray-tracing acceleration structures.

The implementation is distributed under the MIT license; see [LICENSE](./LICENSE).
