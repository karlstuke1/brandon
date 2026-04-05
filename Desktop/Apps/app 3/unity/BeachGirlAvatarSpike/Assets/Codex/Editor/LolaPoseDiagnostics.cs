#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

namespace Codex.BeachGirlSpike.Editor
{
    public static class LolaPoseDiagnostics
    {
        [MenuItem("Codex/Beach Girl Spike/Debug/Dump Lola Arm Axis Diagnostics")]
        public static void DumpLolaArmAxisDiagnostics()
        {
            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(BeachGirlSpikeDefaults.PreferredPrefabPath);
            if (prefab == null)
            {
                Debug.LogError($"Could not load prefab at {BeachGirlSpikeDefaults.PreferredPrefabPath}");
                return;
            }

            var instance = PrefabUtility.InstantiatePrefab(prefab) as GameObject;
            if (instance == null)
            {
                Debug.LogError("Could not instantiate preferred Lola prefab.");
                return;
            }

            try
            {
                var animator = instance.GetComponentInChildren<Animator>(true);
                if (animator == null || !animator.isHuman)
                {
                    Debug.LogError("Lola diagnostics requires a humanoid Animator.");
                    return;
                }

                SampleStableIdle(animator);

                var chest = animator.GetBoneTransform(HumanBodyBones.Chest)
                    ?? animator.GetBoneTransform(HumanBodyBones.UpperChest)
                    ?? instance.transform;
                var leftHand = animator.GetBoneTransform(HumanBodyBones.LeftHand);
                var rightHand = animator.GetBoneTransform(HumanBodyBones.RightHand);
                var bones = new[]
                {
                    animator.GetBoneTransform(HumanBodyBones.LeftShoulder),
                    animator.GetBoneTransform(HumanBodyBones.LeftUpperArm),
                    animator.GetBoneTransform(HumanBodyBones.LeftLowerArm),
                    animator.GetBoneTransform(HumanBodyBones.RightShoulder),
                    animator.GetBoneTransform(HumanBodyBones.RightUpperArm),
                    animator.GetBoneTransform(HumanBodyBones.RightLowerArm)
                };

                foreach (var bone in bones)
                {
                    if (bone == null)
                    {
                        continue;
                    }

                    var trackedHand = IsRightBone(bone.name)
                        ? rightHand
                        : leftHand;
                    if (trackedHand == null)
                    {
                        continue;
                    }

                    DumpBoneDiagnostics(chest, bone, trackedHand);
                }
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(instance);
            }
        }

        private static void SampleStableIdle(Animator animator)
        {
            var controller = animator.runtimeAnimatorController;
            if (controller == null)
            {
                return;
            }

            AnimationClip clip = null;
            foreach (var candidate in controller.animationClips)
            {
                if (candidate != null && candidate.name.Equals("A_Idle_F", StringComparison.OrdinalIgnoreCase))
                {
                    clip = candidate;
                    break;
                }
            }

            clip ??= controller.animationClips.Length > 0 ? controller.animationClips[0] : null;
            if (clip == null)
            {
                return;
            }

            animator.Rebind();
            animator.Update(0f);
            clip.SampleAnimation(animator.gameObject, clip.length * 0.44f);
            animator.enabled = false;
        }

        private static void DumpBoneDiagnostics(Transform chest, Transform bone, Transform trackedHand)
        {
            var baselineRotation = bone.localRotation;
            var baselineHandPosition = trackedHand.position;
            var baselineLocalHandPosition = chest.InverseTransformPoint(baselineHandPosition);
            var entries = new List<string>();

            var offsets = new[]
            {
                new Vector3(12f, 0f, 0f),
                new Vector3(0f, 12f, 0f),
                new Vector3(0f, 0f, 12f),
                new Vector3(-12f, 0f, 0f),
                new Vector3(0f, -12f, 0f),
                new Vector3(0f, 0f, -12f)
            };

            foreach (var offset in offsets)
            {
                bone.localRotation = baselineRotation * Quaternion.Euler(offset);
                var localHandPosition = chest.InverseTransformPoint(trackedHand.position);
                var delta = localHandPosition - baselineLocalHandPosition;
                entries.Add(
                    $"{bone.name} offset={offset} handDelta(localChest)=({delta.x:F3}, {delta.y:F3}, {delta.z:F3})"
                );
            }

            bone.localRotation = baselineRotation;
            Debug.Log(string.Join("\n", entries));
        }

        private static bool IsRightBone(string boneName)
        {
            if (string.IsNullOrWhiteSpace(boneName))
            {
                return false;
            }

            return boneName.IndexOf("Right", StringComparison.OrdinalIgnoreCase) >= 0 ||
                   boneName.EndsWith("_r", StringComparison.OrdinalIgnoreCase) ||
                   boneName.EndsWith(".R", StringComparison.OrdinalIgnoreCase);
        }
    }
}
#endif
