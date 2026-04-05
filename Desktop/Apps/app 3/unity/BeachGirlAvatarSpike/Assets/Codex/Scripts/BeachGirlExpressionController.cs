using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlExpressionController : MonoBehaviour
    {
        private BeachGirlRigResolver rigResolver;
        private BeachGirlConversationRigController conversationRigController;
        private NativeAvatarState state = new NativeAvatarState();
        private NativeAvatarAnimationFrame frame = new NativeAvatarAnimationFrame();

        private FaceBlendShapeMap faceBlendShapeMap;
        private FaceSpeechProfile speechProfile;
        private FaceMimicLibrary mimicLibrary;
        private MicroMotionProfile microMotionProfile;
        private FaceBlendShapeDriver faceDriver;
        private FaceMimicController mimicController;
        private BlinkController blinkController;
        private LiveCallLipSyncController liveCallLipSyncController;
        private MainCharacterSpeechController mainCharacterSpeechController;
        private LiveSpeechPoseController speechPoseController;

        public void Configure(BeachGirlRigResolver resolver, BeachGirlConversationRigController configuredConversationRigController)
        {
            rigResolver = resolver;
            conversationRigController = configuredConversationRigController;
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            faceBlendShapeMap ??= FaceBlendShapeMap.CreateDefault();
            speechProfile ??= FaceSpeechProfile.CreateDefault();
            mimicLibrary ??= FaceMimicLibrary.CreateDefault();
            microMotionProfile ??= MicroMotionProfile.CreateDefault();

            faceDriver = GetOrAdd<FaceBlendShapeDriver>(faceDriver);
            mimicController = GetOrAdd<FaceMimicController>(mimicController);
            blinkController = GetOrAdd<BlinkController>(blinkController);
            liveCallLipSyncController = GetOrAdd<LiveCallLipSyncController>(liveCallLipSyncController);
            mainCharacterSpeechController = GetOrAdd<MainCharacterSpeechController>(mainCharacterSpeechController);
            speechPoseController = GetOrAdd<LiveSpeechPoseController>(speechPoseController);

            faceDriver.Configure(
                faceBlendShapeMap,
                rigResolver.JawBone,
                speechProfile,
                rigResolver.AvatarRoot.GetComponentsInChildren<SkinnedMeshRenderer>(true)
            );
            liveCallLipSyncController.Configure(faceDriver, speechProfile, conversationRigController);
            mainCharacterSpeechController.Configure(faceDriver, conversationRigController);
            speechPoseController.Configure(faceDriver, speechProfile, liveCallLipSyncController, mainCharacterSpeechController);
            mimicController.Configure(
                faceDriver,
                mimicLibrary,
                speechProfile,
                speechPoseController,
                liveCallLipSyncController,
                mainCharacterSpeechController
            );
            blinkController.Configure(faceDriver, microMotionProfile, mimicController);
            liveCallLipSyncController.ApplyConversationState(state);
            speechPoseController.ApplyAnimationFrame(frame);
            mimicController.ApplyAnimationFrame(frame);
        }

        public void ApplyConversationState(NativeAvatarState nextState)
        {
            state = nextState ?? new NativeAvatarState();
            liveCallLipSyncController?.ApplyConversationState(state);
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            frame = nextFrame ?? new NativeAvatarAnimationFrame();
            if (frame.expression == null)
            {
                frame.expression = new NativeAvatarExpression();
            }

            speechPoseController?.ApplyAnimationFrame(frame);
            mimicController?.ApplyAnimationFrame(frame);
        }

        public void ApplyAudioAlignment(NativeAudioAlignmentPacket packet)
        {
            liveCallLipSyncController?.ApplyAudioAlignment(packet);
        }

        public void PlaySpeechUtterance(NativeSpeechUtterance payload)
        {
            var utterance = CharacterUtteranceBuilder.Build(payload);
            if (utterance == null)
            {
                return;
            }

            mainCharacterSpeechController?.Play(utterance, payload.baseWallClockMs);
        }

        public void StopSpeechUtterance()
        {
            mainCharacterSpeechController?.StopPlayback();
        }

        private T GetOrAdd<T>(T existing) where T : Component
        {
            if (existing != null)
            {
                return existing;
            }

            var component = GetComponent<T>();
            if (component == null)
            {
                component = gameObject.AddComponent<T>();
            }

            return component;
        }
    }
}
