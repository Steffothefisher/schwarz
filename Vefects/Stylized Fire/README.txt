VEFECTS - STYLIZED FIRE for GODOT
Version 1.0.3

39 stylized fire effects in nine colour themes (Flames, Dark, Electric, Ethereal, Mystic, Poison, Pure,
Rainbow, Water): two upright flames, two radial (ground) flames per theme, plus camera-oriented, play-once and
single-flame variants of the classic flame. Includes the overview demo scene of the original pack.


REQUIREMENTS
------------
- Godot 4.7 or newer.
- Renderer: Forward+ (recommended).


INSTALLATION
------------
1. Copy the "Vefects" folder into the root of your Godot project (res://).
   The pack must stay at res://Vefects/Stylized Fire/.
2. Open the project and let Godot import the files (the first import takes a few minutes).
3. Recommended: Project > Project Settings > Rendering > Textures >
   Anisotropic Filtering Level = 8x
   so the effects stay sharp when seen at grazing angles, as in the original pack.

The Demo Project download already includes this setting and opens the demo scene.


DEMO
----
Open res://Vefects/Stylized Fire/Demo/VFX_Demo.tscn and press F6 (Run Current Scene).
  Left / Right (or A / D)  change effect
  Space (or R)             replay
  Right mouse drag         orbit the camera
  Mouse wheel              zoom

The scene res://Vefects/Stylized Fire/Demo/Scenes/Stylized Fire.tscn shows every effect at once.
The demo and overview scenes need the Forward+ or Mobile renderer (their post processing).


USING THE EFFECTS
-----------------
Drag any effect scene into your scene, or instance it from code:

    var fx := preload("res://Vefects/Stylized Fire/<path to the effect>.tscn").instantiate()
    add_child(fx)
    fx.global_position = hit_position

Most flames loop. VFX_Stylized_Fire_01_Once plays once; VFX_Stylized_Fire_01_Infinite emits a single
flame that lives forever; VFX_Stylized_Fire_01_Cam_Oriented faces the camera instead of staying upright. The demo
scene uses Demo/Resources/Post/VFX_URP_Post.gd (a Compositor effect) to reproduce the bloom, tonemapping and
vignette of the original Unity scene; the effects do not need it.
Effects are GPUParticles3D nodes and play automatically when they enter the scene tree.
To play an effect again, call restart() on its GPUParticles3D nodes, or instance the scene again.
The pack has no sounds.

To play, pause, stop or restart many effects at once, attach Shared/Scripts/Vefects_VFX_Controller.gd to any parent node
(an effect's root, a group of effects) and use the Play, Pause / Resume, Stop and Restart buttons in the
Inspector, in the editor and in game; from code call play(), pause(), stop() and restart() on that node.
Auto Replay restarts every particle system under it every Replay Interval seconds, one-shot effects included.


FOLDERS
-------
  VFX/<Theme>/Particles/            the effect scenes of each colour theme (VFX_Stylized_Fire_*.tscn)
  VFX/<Theme>/Materials/            materials (ShaderMaterial; *_Mesh.tres = for regular meshes)
  VFX/Shared/Materials/, Textures/  shared materials, noise / mask textures and colour gradients (Textures/LUTs)
  Shared/Shaders/                  shaders (one .gdshaderinc per shader + one .gdshader per variant)
  Shared/Scripts/                  helper scripts
  Demo/Scene/Prefabs/              the effect layouts of the overview scene
  Demo/Scenes/                     the overview scene of the pack
  Demo/Resources/                  demo environment (sky, floor, lighting, post processing, display spheres)
  Demo/                            demo scene


CUSTOMIZING
-----------
The effects use the shaders of Shared/Shaders/ (SH_Vefects_VFX_Stylized_Fire_01 for the upright flames, SH_Vefects_VFX_Stylized_Fire_Radial_01
for the radial flames). Each shader is written once in a .gdshaderinc file; the .gdshader files next to it only
choose its blend mode and culling, and the _Mesh versions draw regular meshes (MeshInstance3D) instead of particles.
The colour of a flame comes from its gradient texture (the "lut" slot, see VFX/Shared/Textures/LUTs): duplicate
a material, pick another gradient or change hue shift, desaturate, erosion, noises or distortion, then assign it to a
duplicated effect scene (Material Override of the GPUParticles3D node). Each texture slot has a "_sampling" setting
(clamp U, clamp V, sRGB) matching the texture it holds. "camera_offset" pulls the flame towards the camera so it
does not cut into nearby geometry.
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
