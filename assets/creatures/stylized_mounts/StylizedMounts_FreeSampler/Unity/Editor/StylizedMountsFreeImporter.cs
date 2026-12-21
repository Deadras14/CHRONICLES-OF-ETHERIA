// Stylized Mounts - FREE Sampler - automatic import setup for Unity.
// Safe next to the other soresa-assets importers (own namespace).
// Keep this file inside a folder named "Editor". It runs whenever a model of the
// pack (any FBX whose path contains "StylizedMounts_FreeSampler") is imported:
//   * clips ending in _loop (idle, walk, trot, gallop, graze, sniff) are set to loop
//   * jump, rear, attack, hit and death stay play-once, so death stays on the ground
//   * the material gets MountPalette_Emission.png (the same setup as the full pack)
//     (URP/Lit and Built-in Standard; HDRP needs its own emission setup)
// If you add this script after the models, right-click the FBX folder > Reimport.
#if UNITY_EDITOR
using UnityEditor;
using UnityEngine;

namespace StylizedMountsFree
{
    public class StylizedMountsFreeImporter : AssetPostprocessor
    {
        bool IsPackAsset => assetPath.Replace('\\', '/').Contains("StylizedMounts_FreeSampler");

        void OnPreprocessAnimation()
        {
            if (!IsPackAsset) return;
            var mi = assetImporter as ModelImporter;
            if (mi == null) return;
            var clips = mi.defaultClipAnimations;
            foreach (var c in clips)
            {
                bool loop = c.name.EndsWith("_loop");
                c.loopTime = loop;
                c.loopPose = loop;
            }
            mi.clipAnimations = clips;
        }

        void OnPostprocessMaterial(Material material)
        {
            if (!IsPackAsset || !material.HasProperty("_EmissionMap")) return;
            string dir = System.IO.Path.GetDirectoryName(assetPath).Replace('\\', '/');
            string path = dir + "/MountPalette_Emission.png";
            context.DependsOnSourceAsset(path);
            var map = AssetDatabase.LoadAssetAtPath<Texture2D>(path);
            if (map == null) return;
            material.SetTexture("_EmissionMap", map);
            if (material.HasProperty("_EmissionColor")) material.SetColor("_EmissionColor", Color.white * 1.6f);
            material.EnableKeyword("_EMISSION");
            material.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
        }
    }
}
#endif
