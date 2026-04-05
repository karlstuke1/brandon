using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlRigResolver : MonoBehaviour
    {
        private readonly Dictionary<string, int> blendShapeIndices = new(StringComparer.OrdinalIgnoreCase);

        public Transform AvatarRoot { get; private set; }
        public Animator AvatarAnimator { get; private set; }
        public Transform HipsBone { get; private set; }
        public Transform SpineLowerBone { get; private set; }
        public Transform SpineMidBone { get; private set; }
        public Transform SpineUpperBone { get; private set; }
        public Transform HeadBone { get; private set; }
        public Transform NeckBone { get; private set; }
        public Transform JawBone { get; private set; }
        public Transform LeftShoulderBone { get; private set; }
        public Transform RightShoulderBone { get; private set; }
        public Transform LeftUpperArmBone { get; private set; }
        public Transform RightUpperArmBone { get; private set; }
        public Transform LeftLowerArmBone { get; private set; }
        public Transform RightLowerArmBone { get; private set; }
        public Transform LeftHandBone { get; private set; }
        public Transform RightHandBone { get; private set; }
        public Transform LeftEyeBone { get; private set; }
        public Transform RightEyeBone { get; private set; }
        public SkinnedMeshRenderer PrimaryFacialRenderer { get; private set; }
        public SkinnedMeshRenderer PrimaryBodyRenderer { get; private set; }
        public Bounds AvatarBounds { get; private set; }
        public Transform FaceFocusTarget { get; private set; }
        public Transform ChestFocusTarget { get; private set; }
        public Transform LookAtTarget { get; private set; }
        public Transform ChestAnchorBone => SpineUpperBone != null ? SpineUpperBone : (SpineMidBone != null ? SpineMidBone : (SpineLowerBone != null ? SpineLowerBone : AvatarRoot));

        public IReadOnlyDictionary<string, int> BlendShapeIndices => blendShapeIndices;

        public void Resolve(NativeAvatarConfiguration configuration)
        {
            AvatarRoot = FindAvatarRoot(configuration);
            if (AvatarRoot == null)
            {
                return;
            }

            AvatarAnimator = AvatarRoot.GetComponentInChildren<Animator>(true);
            HipsBone = ResolveBone(HumanBodyBones.Hips, "pelvis", "hips");
            SpineLowerBone = ResolveBone(HumanBodyBones.Spine, "spine_01", "spine1", "spine");
            SpineMidBone = ResolveBone(HumanBodyBones.Chest, "spine_02", "spine2", "chest");
            SpineUpperBone = ResolveBone(HumanBodyBones.UpperChest, "spine_03", "spine3", "upperchest");
            HeadBone = ResolveBone(HumanBodyBones.Head, "head");
            NeckBone = ResolveBone(HumanBodyBones.Neck, "neck");
            JawBone = ResolveBone(HumanBodyBones.Jaw, "jaw");
            LeftShoulderBone = ResolveBone(HumanBodyBones.LeftShoulder, "clavicle_l", "leftshoulder");
            RightShoulderBone = ResolveBone(HumanBodyBones.RightShoulder, "clavicle_r", "rightshoulder");
            LeftUpperArmBone = ResolveBone(HumanBodyBones.LeftUpperArm, "upperarm_l", "leftupperarm", "arm_l");
            RightUpperArmBone = ResolveBone(HumanBodyBones.RightUpperArm, "upperarm_r", "rightupperarm", "arm_r");
            LeftLowerArmBone = ResolveBone(HumanBodyBones.LeftLowerArm, "lowerarm_l", "leftlowerarm", "forearm_l");
            RightLowerArmBone = ResolveBone(HumanBodyBones.RightLowerArm, "lowerarm_r", "rightlowerarm", "forearm_r");
            LeftHandBone = ResolveBone(HumanBodyBones.LeftHand, "hand_l", "lefthand");
            RightHandBone = ResolveBone(HumanBodyBones.RightHand, "hand_r", "righthand");
            LeftEyeBone = ResolveBone(HumanBodyBones.LeftEye, "eye_l", "l_eye", "lefteye", "eye.l");
            RightEyeBone = ResolveBone(HumanBodyBones.RightEye, "eye_r", "r_eye", "righteye", "eye.r");
            PrimaryFacialRenderer = FindBestFacialRenderer(AvatarRoot);
            PrimaryBodyRenderer = FindBestBodyRenderer(AvatarRoot, PrimaryFacialRenderer);
            AvatarBounds = CalculateBounds(AvatarRoot);

            RebuildBlendShapeIndices();
            EnsureFocusTargets();
        }

        public int ResolveBlendShapeIndex(params string[] hints)
        {
            foreach (var entry in blendShapeIndices)
            {
                for (var index = 0; index < hints.Length; index += 1)
                {
                    if (entry.Key.Contains(hints[index], StringComparison.OrdinalIgnoreCase))
                    {
                        return entry.Value;
                    }
                }
            }

            return -1;
        }

        public int ResolveBodyBlendShapeIndex(params string[] hints)
        {
            if (PrimaryBodyRenderer?.sharedMesh == null)
            {
                return -1;
            }

            for (var index = 0; index < PrimaryBodyRenderer.sharedMesh.blendShapeCount; index += 1)
            {
                var name = PrimaryBodyRenderer.sharedMesh.GetBlendShapeName(index);
                for (var hintIndex = 0; hintIndex < hints.Length; hintIndex += 1)
                {
                    if (name.Contains(hints[hintIndex], StringComparison.OrdinalIgnoreCase))
                    {
                        return index;
                    }
                }
            }

            return -1;
        }

        private Transform FindAvatarRoot(NativeAvatarConfiguration configuration)
        {
            var preferredName = string.IsNullOrWhiteSpace(configuration?.preferredPrefabName)
                ? BeachGirlSpikeDefaults.PreferredPrefabName
                : configuration.preferredPrefabName;

            foreach (var rootObject in SceneManager.GetActiveScene().GetRootGameObjects())
            {
                if (rootObject.name.StartsWith(preferredName, StringComparison.OrdinalIgnoreCase))
                {
                    return rootObject.transform;
                }
            }

            foreach (var rootObject in SceneManager.GetActiveScene().GetRootGameObjects())
            {
                foreach (var candidate in rootObject.GetComponentsInChildren<Transform>(true))
                {
                    if (candidate.name.StartsWith(preferredName, StringComparison.OrdinalIgnoreCase)
                        || candidate.name.Contains("BeachGirl", StringComparison.OrdinalIgnoreCase))
                    {
                        return candidate;
                    }
                }
            }

            return null;
        }

        private static Transform FindBone(Transform root, params string[] hints)
        {
            foreach (var candidate in root.GetComponentsInChildren<Transform>(true))
            {
                for (var index = 0; index < hints.Length; index += 1)
                {
                    if (candidate.name.Contains(hints[index], StringComparison.OrdinalIgnoreCase))
                    {
                        return candidate;
                    }
                }
            }

            return null;
        }

        private Transform ResolveBone(HumanBodyBones humanoidBone, params string[] hints)
        {
            if (AvatarAnimator != null && AvatarAnimator.isHuman)
            {
                var bone = AvatarAnimator.GetBoneTransform(humanoidBone);
                if (bone != null)
                {
                    return bone;
                }
            }

            return FindBone(AvatarRoot, hints);
        }

        private static SkinnedMeshRenderer FindBestFacialRenderer(Transform avatarRoot)
        {
            var renderers = avatarRoot.GetComponentsInChildren<SkinnedMeshRenderer>(true);
            SkinnedMeshRenderer bestRenderer = null;
            var bestScore = -1;

            foreach (var renderer in renderers)
            {
                if (renderer.sharedMesh == null)
                {
                    continue;
                }

                var score = renderer.sharedMesh.blendShapeCount;
                if (renderer.name.Contains("head", StringComparison.OrdinalIgnoreCase))
                {
                    score += 12;
                }

                if (score > bestScore)
                {
                    bestScore = score;
                    bestRenderer = renderer;
                }
            }

            return bestRenderer;
        }

        private static SkinnedMeshRenderer FindBestBodyRenderer(
            Transform avatarRoot,
            SkinnedMeshRenderer facialRenderer
        )
        {
            var renderers = avatarRoot.GetComponentsInChildren<SkinnedMeshRenderer>(true);
            SkinnedMeshRenderer bestRenderer = null;
            var bestScore = int.MinValue;

            foreach (var renderer in renderers)
            {
                if (renderer.sharedMesh == null)
                {
                    continue;
                }

                var score = renderer.sharedMesh.blendShapeCount * 2;

                if (renderer == facialRenderer)
                {
                    score -= 60;
                }

                if (renderer.name.Contains("body", StringComparison.OrdinalIgnoreCase))
                {
                    score += 42;
                }

                if (renderer.name.Contains("skin", StringComparison.OrdinalIgnoreCase)
                    || renderer.name.Contains("torso", StringComparison.OrdinalIgnoreCase))
                {
                    score += 18;
                }

                if (renderer.name.Contains("head", StringComparison.OrdinalIgnoreCase)
                    || renderer.name.Contains("face", StringComparison.OrdinalIgnoreCase))
                {
                    score -= 24;
                }

                if (score > bestScore)
                {
                    bestScore = score;
                    bestRenderer = renderer;
                }
            }

            return bestRenderer ?? facialRenderer;
        }

        private void RebuildBlendShapeIndices()
        {
            blendShapeIndices.Clear();
            if (PrimaryFacialRenderer == null || PrimaryFacialRenderer.sharedMesh == null)
            {
                return;
            }

            for (var index = 0; index < PrimaryFacialRenderer.sharedMesh.blendShapeCount; index += 1)
            {
                var name = PrimaryFacialRenderer.sharedMesh.GetBlendShapeName(index);
                if (!blendShapeIndices.ContainsKey(name))
                {
                    blendShapeIndices.Add(name, index);
                }
            }
        }

        private void EnsureFocusTargets()
        {
            if (AvatarRoot == null)
            {
                return;
            }

            var faceParent = HeadBone != null ? HeadBone : AvatarRoot;
            var chestParent = NeckBone != null && NeckBone.parent != null ? NeckBone.parent : AvatarRoot;

            FaceFocusTarget = EnsureAttachedChild(
                faceParent,
                BeachGirlSpikeDefaults.FaceFocusObjectName,
                ResolveFacePosition()
            );
            ChestFocusTarget = EnsureAttachedChild(
                chestParent,
                BeachGirlSpikeDefaults.ChestFocusObjectName,
                ResolveChestPosition()
            );
            LookAtTarget = EnsureAttachedChild(
                AvatarRoot,
                BeachGirlSpikeDefaults.LookAtTargetObjectName,
                FaceFocusTarget.position + (AvatarRoot.forward * 1.2f)
            );
        }

        private Transform EnsureAttachedChild(Transform parent, string name, Vector3 worldPosition)
        {
            var existing = parent.Find(name);
            if (existing == null)
            {
                existing = new GameObject(name).transform;
                existing.SetParent(parent, false);
            }

            existing.position = worldPosition;
            existing.rotation = Quaternion.identity;
            return existing;
        }

        private Vector3 ResolveFacePosition()
        {
            if (LeftEyeBone != null && RightEyeBone != null)
            {
                return (LeftEyeBone.position + RightEyeBone.position) * 0.5f;
            }

            if (HeadBone != null)
            {
                return HeadBone.position + (Vector3.up * 0.035f);
            }

            return new Vector3(
                AvatarBounds.center.x,
                Mathf.Lerp(AvatarBounds.min.y, AvatarBounds.max.y, 0.82f),
                AvatarBounds.center.z
            );
        }

        private Vector3 ResolveChestPosition()
        {
            if (ChestAnchorBone != null)
            {
                return ChestAnchorBone.position + (Vector3.down * 0.18f);
            }

            return new Vector3(
                AvatarBounds.center.x,
                Mathf.Lerp(AvatarBounds.min.y, AvatarBounds.max.y, 0.58f),
                AvatarBounds.center.z
            );
        }

        public static Bounds CalculateBounds(Transform root)
        {
            var renderers = root.GetComponentsInChildren<Renderer>(true);
            if (renderers.Length == 0)
            {
                return new Bounds(root.position, Vector3.one);
            }

            var bounds = renderers[0].bounds;
            for (var index = 1; index < renderers.Length; index += 1)
            {
                bounds.Encapsulate(renderers[index].bounds);
            }

            return bounds;
        }
    }
}
