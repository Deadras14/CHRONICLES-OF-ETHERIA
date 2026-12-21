STYLIZED MOUNTS - FREE SAMPLER - 2 rigged low poly riding animals with saddles, 18 animations
=====================================================================================

A riding horse and a raptor, saddled and ready to ride. They are the same files as in the full
Stylized Mounts pack: nothing is cut down.

CONTENTS
  FBX/          2 mounts for Unity / Unreal (animations as takes) + palette + emission map
  GLB/          2 mounts for Godot, Three.js, web and Blender (animations and textures included)
  Textures/     MountPalette.png + MountPalette_Emission.png
  Unity/        Editor/StylizedMountsFreeImporter.cs - sets up looping and the material on import
  Previews~/    pictures (Unity and Godot skip this folder)
  catalog.json  size, triangles, bones, clip lengths, seat bone and height, mass, suggested capsule

MOUNTS          TRIS  BONES  SEAT HEIGHT   SEAT BONE
  Riding horse    6032   25   1.54 m        riding_horse_saddle_seat
  Raptor          3238   24   1.42 m        raptor_saddle_seat

ANIMATIONS (names start with the mount's name, for example riding_horse_gallop_loop)
  Riding horse (9): idle_loop, walk_loop, trot_loop, gallop_loop, graze_loop, jump, rear, hit, death
  Raptor (9):       idle_loop, walk_loop, trot_loop, gallop_loop, sniff_loop, jump, attack, hit, death
  Clips ending in _loop loop. The others play once, and death stays on the ground.
  The raptor's bite lands on frame 19 of its attack (30 fps).
  Clips are in place (no root motion): move the mount with your own code.

THE RIDER SEAT (no rider character is included)
  The seat bone sits on top of the saddle and moves with it in every animation.
  - Unity: make your rider a child of that bone, reset its local position and play a sitting pose.
  - Godot: add a BoneAttachment3D under the Skeleton3D, choose the seat bone, and put your rider inside.

UNITY (Unity 6, URP or Built-in): copy the folder "StylizedMounts_FreeSampler" into Assets (keep the name). Rig type: Generic.
GODOT 4: drag the GLB files in, or the whole folder. Clips ending in _loop already loop.
UNREAL: import the FBX as a Skeletal Mesh with "Import Animations" on. Not tested by us.

Real-world scale in metres, pivot on the ground, facing forward (Blender -Y = Unity +Z = Godot forward).
One material and one palette (the same one as the full pack): recolour by editing MountPalette.png.

WANT THE FULL SET? Stylized Mounts has 11 mounts and 100 animations: an armoured war horse, pony, donkey,
camel, fantasy stag, giant wolf, war boar, bear and a flying griffin, plus the Blender source.
  https://soresa-assets.itch.io/stylized-mounts

License: see LICENSE.txt

VERSION HISTORY
  1.0  First release.
