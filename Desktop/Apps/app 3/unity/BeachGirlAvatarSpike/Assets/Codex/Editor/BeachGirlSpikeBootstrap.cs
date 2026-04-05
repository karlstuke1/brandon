#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEditor.Rendering;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;

namespace Codex.BeachGirlSpike.Editor
{
    public static class BeachGirlSpikeBootstrap
    {
        private const string URPPipelineAssetPath =
            "Assets/Ida Faber/Shaders/URPDefaultResources/UniversalRenderPipelineAsset.asset";
        private const string SilverHairMaterialPath =
            "Assets/Ida Faber/KPOP Lola/Materials/Base/MAT_LOLA_HAIR_Blonde_02.mat";
        private const string BlueEyesMaterialPath =
            "Assets/Ida Faber/KPOP Lola/Materials/Base/MAT_LOLA_EYES_Blue.mat";
        private const string GeneratedRootPath = "Assets/Codex/Generated";
        private const string GeneratedMaterialsPath = GeneratedRootPath + "/Materials";
        private const string GeneratedAnimationPath = GeneratedRootPath + "/Animation";
        private const string GeneratedClipsPath = GeneratedAnimationPath + "/Clips";
        private const string GeneratedControllersPath = GeneratedAnimationPath + "/Controllers";
        private const string GeneratedImportedPath = GeneratedRootPath + "/Imported";
        private const string GeneratedStageGroundMaterialPath = GeneratedMaterialsPath + "/MAT_LolaStageGround.mat";
        private const string GeneratedIdleAnimationPath = GeneratedImportedPath + "/A_Idle_F.fbx";
        private const string GeneratedUpperBodyNeutralClipPath = GeneratedClipsPath + "/UpperBodyNeutral.anim";
        private const string GeneratedUpperBodyMaskPath = GeneratedControllersPath + "/LolaUpperBody.mask";
        private const string GeneratedMainAnimatorControllerPath = GeneratedControllersPath + "/LolaMainAnimator.controller";
        private const string ReferenceIdleAnimationSourcePath =
            "/Users/work/Desktop/KI Freundin/UnityCharacter/Assets/IdaFaber/Demo/A_Idle_F.fbx";
        private const string ReferenceIdleAnimationSourceMetaPath =
            "/Users/work/Desktop/KI Freundin/UnityCharacter/Assets/IdaFaber/Demo/A_Idle_F.fbx.meta";
        private const string PreviewOutputPath = "/tmp/lola-current-preview.png";

        [MenuItem("Codex/Beach Girl Spike/Prepare Provided Scene")]
        public static void PrepareProvidedScene()
        {
            EnsureAssetFolderHierarchy();
            EnsureURPEnabled();

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var preferredRoot = InstantiatePreferredAvatar(scene);
            if (preferredRoot == null)
            {
                throw new FileNotFoundException(
                    $"Preferred avatar prefab missing at {BeachGirlSpikeDefaults.PreferredPrefabPath}"
                );
            }

            preferredRoot.name = BeachGirlSpikeDefaults.PreferredPrefabName;
            ConfigurePreferredAvatarPlacement(preferredRoot);
            CreateStage(scene, preferredRoot);
            CreateBridgeObject();

            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene, BeachGirlSpikeDefaults.PreferredScenePath))
            {
                throw new IOException($"Unable to save scene to {BeachGirlSpikeDefaults.PreferredScenePath}");
            }

            EditorBuildSettings.scenes = new[]
            {
                new EditorBuildSettingsScene(BeachGirlSpikeDefaults.PreferredScenePath, true)
            };

            AssetDatabase.ImportAsset(BeachGirlSpikeDefaults.PreferredScenePath, ImportAssetOptions.ForceUpdate);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log($"Prepared Lola scene at {BeachGirlSpikeDefaults.PreferredScenePath}");
        }

        [MenuItem("Codex/Beach Girl Spike/Capture Preview")]
        public static void CapturePreview()
        {
            PrepareProvidedScene();
            var scene = EditorSceneManager.OpenScene(BeachGirlSpikeDefaults.PreferredScenePath, OpenSceneMode.Single);
            if (!scene.IsValid())
            {
                throw new InvalidOperationException("Failed to open generated Lola scene.");
            }

            var director = UnityEngine.Object.FindObjectOfType<BeachGirlAvatarDirector>();
            if (director == null)
            {
                throw new InvalidOperationException("Generated scene is missing BeachGirlAvatarDirector.");
            }

            director.ApplyConfiguration(new NativeAvatarConfiguration());
            director.ApplyAnimationFrame(new NativeAvatarAnimationFrame
            {
                mode = "background",
                phase = "listening",
                cameraPreset = "waistUp",
                affect = "warm",
                gesture = "none",
                expression = new NativeAvatarExpression
                {
                    eyeContact = 0.82f,
                    smile = 0.08f
                }
            });

            foreach (var animator in UnityEngine.Object.FindObjectsOfType<Animator>())
            {
                animator.Update(0.45f);
                animator.Update(1f / 60f);
            }

            var camera = UnityEngine.Object.FindObjectsOfType<Camera>()
                .FirstOrDefault(candidate => candidate.name.Equals("PresentationCamera", StringComparison.Ordinal));
            if (camera == null)
            {
                throw new InvalidOperationException("PresentationCamera was not created by the runtime.");
            }

            var width = 1179;
            var height = 2556;
            var previousActive = RenderTexture.active;
            var previousTarget = camera.targetTexture;
            var renderTexture = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32);
            var texture = new Texture2D(width, height, TextureFormat.RGBA32, false);

            try
            {
                camera.targetTexture = renderTexture;
                RenderTexture.active = renderTexture;
                camera.Render();
                texture.ReadPixels(new Rect(0, 0, width, height), 0, 0);
                texture.Apply();
                File.WriteAllBytes(PreviewOutputPath, texture.EncodeToPNG());
            }
            finally
            {
                camera.targetTexture = previousTarget;
                RenderTexture.active = previousActive;
                UnityEngine.Object.DestroyImmediate(renderTexture);
                UnityEngine.Object.DestroyImmediate(texture);
            }

            Debug.Log($"Captured Lola preview to {PreviewOutputPath}");
        }

        private static void EnsureAssetFolderHierarchy()
        {
            EnsureFolder("Assets", "Codex");
            EnsureFolder("Assets/Codex", "Scenes");
            EnsureFolder("Assets/Codex", "Generated");
            EnsureFolder("Assets/Codex/Generated", "Materials");
            EnsureFolder("Assets/Codex/Generated", "Animation");
            EnsureFolder("Assets/Codex/Generated/Animation", "Clips");
            EnsureFolder("Assets/Codex/Generated/Animation", "Controllers");
            EnsureFolder("Assets/Codex/Generated", "Imported");
        }

        private static void EnsureFolder(string parentPath, string folderName)
        {
            var folderPath = $"{parentPath}/{folderName}";
            if (!AssetDatabase.IsValidFolder(folderPath))
            {
                AssetDatabase.CreateFolder(parentPath, folderName);
            }
        }

        private static void EnsureURPEnabled()
        {
            var pipelineAsset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(URPPipelineAssetPath);
            if (pipelineAsset == null)
            {
                throw new InvalidOperationException($"Could not load URP asset at {URPPipelineAssetPath}.");
            }

            ResourceReloader.ReloadAllNullIn(pipelineAsset, UniversalRenderPipelineAsset.packagePath);
            GraphicsSettings.defaultRenderPipeline = pipelineAsset;
            QualitySettings.renderPipeline = pipelineAsset;
            EditorUtility.SetDirty(pipelineAsset);
        }

        private static GameObject InstantiatePreferredAvatar(Scene scene)
        {
            var prefabAsset = AssetDatabase.LoadAssetAtPath<GameObject>(BeachGirlSpikeDefaults.PreferredPrefabPath);
            if (prefabAsset == null)
            {
                return null;
            }

            var instance = PrefabUtility.InstantiatePrefab(prefabAsset, scene) as GameObject;
            if (instance == null)
            {
                return null;
            }

            instance.name = BeachGirlSpikeDefaults.PreferredPrefabName;
            ApplyVisualMaterialPreset(instance);
            ConfigureCharacterAnimator(instance);
            return instance;
        }

        private static void ApplyVisualMaterialPreset(GameObject instance)
        {
            if (instance == null)
            {
                return;
            }

            var silverHairMaterial = AssetDatabase.LoadAssetAtPath<Material>(SilverHairMaterialPath);
            var blueEyesMaterial = AssetDatabase.LoadAssetAtPath<Material>(BlueEyesMaterialPath);
            if (silverHairMaterial == null && blueEyesMaterial == null)
            {
                return;
            }

            foreach (var renderer in instance.GetComponentsInChildren<Renderer>(true))
            {
                var sharedMaterials = renderer.sharedMaterials;
                var didChange = false;

                if (silverHairMaterial != null &&
                    renderer.name.Contains("SK_LOLA_HAIR", StringComparison.OrdinalIgnoreCase))
                {
                    for (var index = 0; index < sharedMaterials.Length; index += 1)
                    {
                        if (sharedMaterials[index] == silverHairMaterial)
                        {
                            continue;
                        }

                        sharedMaterials[index] = silverHairMaterial;
                        didChange = true;
                    }
                }

                if (blueEyesMaterial != null &&
                    renderer.name.Contains("SK_LOLA_EYES", StringComparison.OrdinalIgnoreCase))
                {
                    for (var index = 0; index < sharedMaterials.Length; index += 1)
                    {
                        if (sharedMaterials[index] == blueEyesMaterial)
                        {
                            continue;
                        }

                        sharedMaterials[index] = blueEyesMaterial;
                        didChange = true;
                    }
                }

                for (var index = 0; index < sharedMaterials.Length; index += 1)
                {
                    var material = sharedMaterials[index];
                    if (material == null)
                    {
                        continue;
                    }

                    if (silverHairMaterial != null &&
                        material.name.Contains("MAT_LOLA_HAIR_", StringComparison.OrdinalIgnoreCase))
                    {
                        sharedMaterials[index] = silverHairMaterial;
                        didChange = true;
                        continue;
                    }

                    if (blueEyesMaterial != null &&
                        material.name.Contains("MAT_LOLA_EYES_", StringComparison.OrdinalIgnoreCase))
                    {
                        sharedMaterials[index] = blueEyesMaterial;
                        didChange = true;
                    }
                }

                if (didChange)
                {
                    renderer.sharedMaterials = sharedMaterials;
                }
            }
        }

        private static void ConfigureCharacterAnimator(GameObject instance)
        {
            if (instance == null)
            {
                return;
            }

            var animator = instance.GetComponentInChildren<Animator>(true);
            if (animator == null)
            {
                Debug.LogWarning("Preferred Lola prefab is missing an Animator.");
                return;
            }

            var upperBodyMask = EnsureUpperBodyMask();
            var upperBodyNeutralClip = EnsureUpperBodyNeutralClip();
            var controller = EnsureMainAnimatorController(upperBodyMask, upperBodyNeutralClip);
            if (controller == null)
            {
                throw new InvalidOperationException("Unable to create the Lola animator controller.");
            }

            animator.runtimeAnimatorController = controller;
            animator.applyRootMotion = false;
            animator.cullingMode = AnimatorCullingMode.AlwaysAnimate;
            animator.updateMode = AnimatorUpdateMode.Normal;
            EditorUtility.SetDirty(animator);
        }

        private static void ConfigurePreferredAvatarPlacement(GameObject preferredRoot)
        {
            var bounds = BeachGirlRigResolver.CalculateBounds(preferredRoot.transform);
            preferredRoot.transform.position -= new Vector3(bounds.center.x, bounds.min.y, bounds.center.z);
            preferredRoot.transform.rotation = Quaternion.identity;
        }

        private static void CreateStage(Scene scene, GameObject preferredRoot)
        {
            RenderSettings.fog = false;
            RenderSettings.skybox = null;
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.92f, 0.90f, 0.91f, 1f);
            RenderSettings.reflectionIntensity = 0.62f;
            RenderSettings.defaultReflectionMode = DefaultReflectionMode.Skybox;
            DynamicGI.UpdateEnvironment();

            var bounds = BeachGirlRigResolver.CalculateBounds(preferredRoot.transform);
            var stageRoot = new GameObject("Stage");
            SceneManager.MoveGameObjectToScene(stageRoot, scene);

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Floor";
            SceneManager.MoveGameObjectToScene(ground, scene);
            ground.transform.SetParent(stageRoot.transform, false);
            var groundSize = Mathf.Max(bounds.size.x, bounds.size.z) * 1.8f + 4.5f;
            ground.transform.position = Vector3.zero;
            ground.transform.localScale = new Vector3(groundSize / 10f, 1f, groundSize / 10f);
            ground.GetComponent<MeshRenderer>().sharedMaterial = EnsureStageGroundMaterial();

            var focusPoint = bounds.center + new Vector3(0f, bounds.size.y * 0.70f, 0f);

            var keyLight = new GameObject("Key Light").AddComponent<Light>();
            SceneManager.MoveGameObjectToScene(keyLight.gameObject, scene);
            keyLight.type = LightType.Directional;
            keyLight.color = new Color(1f, 0.96f, 0.92f, 1f);
            keyLight.intensity = 1.38f;
            keyLight.transform.rotation = Quaternion.Euler(28f, -20f, 0f);

            var fillLight = new GameObject("Fill Light").AddComponent<Light>();
            SceneManager.MoveGameObjectToScene(fillLight.gameObject, scene);
            fillLight.type = LightType.Point;
            fillLight.color = new Color(1f, 0.90f, 0.84f, 1f);
            fillLight.intensity = 0.96f;
            fillLight.range = 8.5f;
            fillLight.transform.position = focusPoint + new Vector3(0.95f, 0.68f, 1.25f);

            var rimLight = new GameObject("Rim Light").AddComponent<Light>();
            SceneManager.MoveGameObjectToScene(rimLight.gameObject, scene);
            rimLight.type = LightType.Point;
            rimLight.color = new Color(1f, 0.84f, 0.76f, 1f);
            rimLight.intensity = 0.54f;
            rimLight.range = 9f;
            rimLight.transform.position = focusPoint + new Vector3(-1.1f, 0.82f, -1.28f);
        }

        private static Material LoadMaterialOrFallback(string materialPath, string materialName, Color color)
        {
            var material = AssetDatabase.LoadAssetAtPath<Material>(materialPath);
            if (material != null)
            {
                return material;
            }

            var shader = Shader.Find("Universal Render Pipeline/Lit")
                ?? Shader.Find("Universal Render Pipeline/Simple Lit")
                ?? Shader.Find("Standard");
            if (shader == null)
            {
                throw new InvalidOperationException($"Unable to resolve a fallback shader for {materialName}.");
            }

            var fallback = new Material(shader)
            {
                name = materialName
            };

            if (fallback.HasProperty("_BaseColor"))
            {
                fallback.SetColor("_BaseColor", color);
            }

            if (fallback.HasProperty("_Color"))
            {
                fallback.SetColor("_Color", color);
            }

            return fallback;
        }

        private static Material EnsureStageGroundMaterial()
        {
            var stageMaterial = AssetDatabase.LoadAssetAtPath<Material>(GeneratedStageGroundMaterialPath);
            if (stageMaterial == null)
            {
                var shader = Shader.Find("Universal Render Pipeline/Lit")
                    ?? Shader.Find("Universal Render Pipeline/Simple Lit")
                    ?? Shader.Find("Standard");
                if (shader == null)
                {
                    throw new InvalidOperationException("Unable to resolve a shader for the Lola stage material.");
                }

                stageMaterial = new Material(shader)
                {
                    name = "MAT_LolaStageGround"
                };
                AssetDatabase.CreateAsset(stageMaterial, GeneratedStageGroundMaterialPath);
            }

            if (stageMaterial.HasProperty("_BaseColor"))
            {
                stageMaterial.SetColor("_BaseColor", new Color(0.96f, 0.94f, 0.95f, 1f));
            }

            if (stageMaterial.HasProperty("_Color"))
            {
                stageMaterial.SetColor("_Color", new Color(0.96f, 0.94f, 0.95f, 1f));
            }

            if (stageMaterial.HasProperty("_Smoothness"))
            {
                stageMaterial.SetFloat("_Smoothness", 0.22f);
            }

            if (stageMaterial.HasProperty("_Glossiness"))
            {
                stageMaterial.SetFloat("_Glossiness", 0.22f);
            }

            if (stageMaterial.HasProperty("_Metallic"))
            {
                stageMaterial.SetFloat("_Metallic", 0f);
            }

            if (stageMaterial.HasProperty("_EmissionColor"))
            {
                stageMaterial.SetColor("_EmissionColor", Color.black);
            }

            EditorUtility.SetDirty(stageMaterial);
            AssetDatabase.SaveAssets();
            return stageMaterial;
        }

        private static AnimationClip EnsureUpperBodyNeutralClip()
        {
            var clip = AssetDatabase.LoadAssetAtPath<AnimationClip>(GeneratedUpperBodyNeutralClipPath);
            if (clip == null)
            {
                clip = new AnimationClip
                {
                    name = "UpperBodyNeutral"
                };

                AssetDatabase.CreateAsset(clip, GeneratedUpperBodyNeutralClipPath);
            }

            EditorUtility.SetDirty(clip);
            AssetDatabase.SaveAssets();
            return clip;
        }

        private static AvatarMask EnsureUpperBodyMask()
        {
            var mask = AssetDatabase.LoadAssetAtPath<AvatarMask>(GeneratedUpperBodyMaskPath);
            if (mask != null)
            {
                return mask;
            }

            mask = new AvatarMask();
            AssetDatabase.CreateAsset(mask, GeneratedUpperBodyMaskPath);

            for (var partIndex = 0; partIndex < (int)AvatarMaskBodyPart.LastBodyPart; partIndex += 1)
            {
                mask.SetHumanoidBodyPartActive((AvatarMaskBodyPart)partIndex, false);
            }

            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.Body, true);
            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.Head, true);
            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.LeftArm, true);
            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.RightArm, true);
            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.LeftFingers, true);
            mask.SetHumanoidBodyPartActive(AvatarMaskBodyPart.RightFingers, true);

            EditorUtility.SetDirty(mask);
            AssetDatabase.SaveAssets();
            return mask;
        }

        private static AnimatorController EnsureMainAnimatorController(
            AvatarMask upperBodyMask,
            AnimationClip upperBodyNeutralClip)
        {
            EnsureReferenceIdleAnimationImported();

            var idleClip = LoadClip(GeneratedIdleAnimationPath, "A_Idle_F");
            if (idleClip == null)
            {
                throw new InvalidOperationException($"Could not load a retargetable idle clip from {GeneratedIdleAnimationPath}.");
            }

            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(GeneratedMainAnimatorControllerPath);
            if (controller == null)
            {
                controller = AnimatorController.CreateAnimatorControllerAtPath(GeneratedMainAnimatorControllerPath);
            }

            EnsureAnimatorParameter(controller, "ConversationMode", AnimatorControllerParameterType.Int);
            EnsureAnimatorParameter(controller, "SpeechEnergy", AnimatorControllerParameterType.Float);

            var layers = controller.layers;
            if (layers.Length == 0)
            {
                controller.AddLayer("Base Layer");
                layers = controller.layers;
            }

            var baseLayer = layers[0];
            baseLayer.name = "Base Layer";
            if (baseLayer.stateMachine == null)
            {
                baseLayer.stateMachine = new AnimatorStateMachine();
                AssetDatabase.AddObjectToAsset(baseLayer.stateMachine, controller);
            }

            var listenState = EnsureState(baseLayer.stateMachine, "ListenIdle", new Vector3(240f, 60f));
            listenState.motion = idleClip;
            listenState.speed = 0.92f;
            listenState.cycleOffset = 0.44f;

            var talkState = EnsureState(baseLayer.stateMachine, "TalkIdle", new Vector3(520f, 60f));
            talkState.motion = idleClip;
            talkState.speed = 0.82f;
            talkState.cycleOffset = 0.52f;

            var thinkingState = EnsureState(baseLayer.stateMachine, "ThinkingIdle", new Vector3(380f, 220f));
            thinkingState.motion = idleClip;
            thinkingState.speed = 0.76f;
            thinkingState.cycleOffset = 0.32f;

            baseLayer.stateMachine.defaultState = listenState;
            EnsureModeTransition(listenState, talkState, ConversationMode.Talk);
            EnsureModeTransition(listenState, thinkingState, ConversationMode.Think);
            EnsureModeTransition(talkState, listenState, ConversationMode.Listen);
            EnsureModeTransition(talkState, thinkingState, ConversationMode.Think);
            EnsureModeTransition(thinkingState, listenState, ConversationMode.Listen);
            EnsureModeTransition(thinkingState, talkState, ConversationMode.Talk);
            layers[0] = baseLayer;

            AnimatorControllerLayer upperBodyLayer;
            if (layers.Length > 1)
            {
                upperBodyLayer = layers[1];
                if (upperBodyLayer.stateMachine == null)
                {
                    upperBodyLayer.stateMachine = new AnimatorStateMachine();
                    AssetDatabase.AddObjectToAsset(upperBodyLayer.stateMachine, controller);
                }
            }
            else
            {
                var upperBodyStateMachine = new AnimatorStateMachine
                {
                    name = "UpperBodyGestures"
                };
                AssetDatabase.AddObjectToAsset(upperBodyStateMachine, controller);
                upperBodyLayer = new AnimatorControllerLayer
                {
                    name = "UpperBodyGestures",
                    stateMachine = upperBodyStateMachine
                };
                layers = new[] { layers[0], upperBodyLayer };
            }

            upperBodyLayer.name = "UpperBodyGestures";
            upperBodyLayer.avatarMask = upperBodyMask;
            upperBodyLayer.blendingMode = AnimatorLayerBlendingMode.Override;
            upperBodyLayer.defaultWeight = 1f;
            upperBodyLayer.iKPass = false;
            upperBodyLayer.syncedLayerAffectsTiming = false;

            var neutralState = EnsureState(upperBodyLayer.stateMachine, "Neutral", new Vector3(240f, 60f));
            neutralState.motion = upperBodyNeutralClip;
            neutralState.speed = 1f;
            upperBodyLayer.stateMachine.defaultState = neutralState;
            layers[1] = upperBodyLayer;

            controller.layers = layers;
            EditorUtility.SetDirty(controller);
            AssetDatabase.SaveAssets();
            return controller;
        }

        private static void EnsureReferenceIdleAnimationImported()
        {
            if (AssetDatabase.LoadAssetAtPath<UnityEngine.Object>(GeneratedIdleAnimationPath) != null)
            {
                return;
            }

            if (!File.Exists(ReferenceIdleAnimationSourcePath))
            {
                throw new FileNotFoundException(
                    $"Reference idle animation is missing at {ReferenceIdleAnimationSourcePath}"
                );
            }

            var idleTargetAbsolutePath = AbsoluteProjectPath(GeneratedIdleAnimationPath);
            var targetDirectory = Path.GetDirectoryName(idleTargetAbsolutePath);
            if (string.IsNullOrWhiteSpace(targetDirectory))
            {
                throw new InvalidOperationException($"Unable to resolve directory for {GeneratedIdleAnimationPath}");
            }

            Directory.CreateDirectory(targetDirectory);
            File.Copy(ReferenceIdleAnimationSourcePath, idleTargetAbsolutePath, true);

            if (File.Exists(ReferenceIdleAnimationSourceMetaPath))
            {
                File.Copy(ReferenceIdleAnimationSourceMetaPath, $"{idleTargetAbsolutePath}.meta", true);
            }

            AssetDatabase.ImportAsset(GeneratedIdleAnimationPath, ImportAssetOptions.ForceSynchronousImport);
            AssetDatabase.Refresh();
        }

        private static string AbsoluteProjectPath(string assetPath)
        {
            var projectRoot = Directory.GetParent(Application.dataPath)?.FullName;
            if (string.IsNullOrWhiteSpace(projectRoot))
            {
                throw new InvalidOperationException("Unable to resolve Unity project root.");
            }

            return Path.Combine(projectRoot, assetPath);
        }

        private static AnimationClip LoadClip(string assetPath, string clipName)
        {
            var clips = AssetDatabase
                .LoadAllAssetsAtPath(assetPath)
                .OfType<AnimationClip>()
                .Where(candidate => !candidate.name.StartsWith("__preview__", StringComparison.OrdinalIgnoreCase))
                .ToArray();

            return clips.FirstOrDefault(candidate => candidate.name == clipName) ?? clips.FirstOrDefault();
        }

        private static void EnsureAnimatorParameter(
            AnimatorController controller,
            string parameterName,
            AnimatorControllerParameterType parameterType)
        {
            foreach (var parameter in controller.parameters)
            {
                if (parameter.name == parameterName)
                {
                    return;
                }
            }

            controller.AddParameter(parameterName, parameterType);
        }

        private static AnimatorState EnsureState(
            AnimatorStateMachine stateMachine,
            string stateName,
            Vector3 position)
        {
            foreach (var childState in stateMachine.states)
            {
                if (childState.state != null && childState.state.name == stateName)
                {
                    return childState.state;
                }
            }

            return stateMachine.AddState(stateName, position);
        }

        private static void EnsureModeTransition(AnimatorState fromState, AnimatorState toState, ConversationMode mode)
        {
            foreach (var transition in fromState.transitions)
            {
                if (transition.destinationState != toState)
                {
                    continue;
                }

                foreach (var condition in transition.conditions)
                {
                    if (condition.parameter == "ConversationMode"
                        && condition.mode == AnimatorConditionMode.Equals
                        && Mathf.Approximately(condition.threshold, (float)mode))
                    {
                        return;
                    }
                }
            }

            var newTransition = fromState.AddTransition(toState);
            newTransition.hasExitTime = false;
            newTransition.hasFixedDuration = true;
            newTransition.duration = 0.22f;
            newTransition.offset = 0f;
            newTransition.interruptionSource = TransitionInterruptionSource.None;
            newTransition.AddCondition(AnimatorConditionMode.Equals, (float)mode, "ConversationMode");
        }

        private static void CreateBridgeObject()
        {
            var bridgeObject = GameObject.Find(BeachGirlSpikeDefaults.BridgeObjectName) ??
                new GameObject(BeachGirlSpikeDefaults.BridgeObjectName);
            if (bridgeObject.GetComponent<AvatarBridgeReceiver>() == null)
            {
                bridgeObject.AddComponent<AvatarBridgeReceiver>();
            }

            var directorTransform = bridgeObject.transform.Find("AvatarDirector");
            var directorObject = directorTransform != null
                ? directorTransform.gameObject
                : new GameObject("AvatarDirector");
            directorObject.transform.SetParent(bridgeObject.transform, false);
            EnsureComponent<BeachGirlAvatarDirector>(directorObject);
            EnsureComponent<BeachGirlRigResolver>(directorObject);
            EnsureComponent<BeachGirlCameraRig>(directorObject);
            EnsureComponent<BeachGirlMotionController>(directorObject);
            EnsureComponent<BeachGirlExpressionController>(directorObject);
            EnsureComponent<BeachGirlBodyShapeController>(directorObject);
            EnsureComponent<BeachGirlMaterialCompatibilityController>(directorObject);
            EnsureComponent<BeachGirlLookAtController>(directorObject);
            EnsureComponent<BeachGirlConversationRigController>(directorObject);
            EnsureComponent<BeachGirlPerformanceController>(directorObject);
        }

        private static void EnsureComponent<T>(GameObject target) where T : Component
        {
            if (target.GetComponent<T>() == null)
            {
                target.AddComponent<T>();
            }
        }
    }
}
#endif
