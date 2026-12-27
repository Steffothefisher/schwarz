VEFECTS - FREE BLOOD VFX for GODOT
Version 1.0.3

60 lit blood splat effects for the floor: radial and directional splats (single, randomly rotated, bunch and extra
versions), each as a looping effect and as a one shot (Once/), plus grayscale "Pure" splats in
eight colors (black, blue, green, orange, pink, purple, white, yellow) for any colored liquid.
Includes the overview demo scene of the original pack.


REQUIREMENTS
------------
- Godot 4.7 or newer.
- Renderer: Forward+ (recommended).


INSTALLATION
------------
1. Copy the "Vefects" folder into the root of your Godot project (res://).
   The pack must stay at res://Vefects/Free Blood VFX/.
2. Open the project and let Godot import the files (the first import takes a few minutes).
3. Recommended: Project > Project Settings > Rendering > Textures >
   Anisotropic Filtering Level = 8x
   so the effects stay sharp when seen at grazing angles, as in the original pack.

The Demo Project download already includes this setting and opens the demo scene.


DEMO
----
Open res://Vefects/Free Blood VFX/Demo/VFX_Demo.tscn and press F6 (Run Current Scene).
  Left / Right (or A / D)  change effect
  Space (or R)             replay
  Right mouse drag         orbit the camera
  Mouse wheel              zoom

The scene res://Vefects/Free Blood VFX/Demo/Scenes/Free Blood VFX Scene.tscn shows every effect at once.
The demo and overview scenes need the Forward+ or Mobile renderer (their post processing).


USING THE EFFECTS
-----------------
Drag any effect scene into your scene, or instance it from code:

    var fx := preload("res://Vefects/Free Blood VFX/<path to the effect>.tscn").instantiate()
    add_child(fx)
    fx.global_position = hit_position

The effects in VFX/Particles/ and Color Variations/ loop; the ones in Once/ play once. The demo scene uses
Demo/Resources/Post/VFX_URP_Post.gd (a Compositor effect) to reproduce the bloom, tonemapping and vignette of the
original Unity scene; the effects do not need it.
Effects are GPUParticles3D nodes and play automatically when they enter the scene tree.
To play an effect again, call restart() on its GPUParticles3D nodes, or instance the scene again.
The pack has no sound effects.

To play, pause, stop or restart many effects at once, attach Shared/Scripts/Vefects_VFX_Controller.gd to any parent node
(an effect's root, a group of effects) and use the Play, Pause / Resume, Stop and Restart buttons in the
Inspector, in the editor and in game; from code call play(), pause(), stop() and restart() on that node.
Auto Replay restarts every particle system under it every Replay Interval seconds, one-shot effects included.


FOLDERS
-------
  VFX/Particles/                    looping splat effects (VFX_Splat_*.tscn)
  VFX/Particles/Once/               the same splats, played once
  VFX/Particles/Color Variations/   the grayscale splats in eight colors
  VFX/Materials/, VFX/Textures/     materials (ShaderMaterial), splat textures and color LUTs
  Shared/Shaders/                  shaders (one .gdshaderinc per shader + one .gdshader per variant)
  Shared/Scripts/                  helper scripts
  Demo/Scene/Prefabs/              the effect layout of the overview scene
  Demo/Scenes/                     the overview scene of the pack
  Demo/Resources/                  demo environment (sky, floor, lighting, post processing)
  Demo/                            demo scene


CUSTOMIZING
-----------
The effects use the shaders of Shared/Shaders/ (SH_Vefects_URP_Free_Blood_01_Lit, a lit shader: the splats react to the scene lights
and reflections). The shader is written once in a .gdshaderinc file; the .gdshader files next to it only choose its
blend mode and culling, and the _Mesh version draws regular meshes (MeshInstance3D) instead of particles.
Duplicate a material and change its LUT (color ramp, VFX/Textures/LUTs/), hue shift, smoothness or erosion,
then assign it to a duplicated effect scene (Material Override of the GPUParticles3D node). The "Pure" materials
take their color from the particle color, so a new color only needs a new start color on the effect. Each texture
slot has a "_sampling" setting (clamp U, clamp V, sRGB) matching the texture it holds.
The particle settings of each effect are in the process material of its GPUParticles3D node
(Inspector > Process Material).


SUPPORT
-------
Join our Discord server: https://discord.gg/VeRbY8kMaD
Questions: info@vefects.com
More info about our products: https://vefects.com/
Instagram: https://www.instagram.com/vefects/
X / Twitter: https://twitter.com/vefects/
LinkedIn: https://www.linkedin.com/company/vefects
YouTube: https://www.youtube.com/channel/UCC8Ookxa2TOdCoKRT4wLcbA/videos

Have fun! :)
