using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class GazeController : MonoBehaviour
    {
        [SerializeField] private Transform cameraTransform;
        [SerializeField] private Transform chestTransform;
        [SerializeField] private Transform headTransform;
        [SerializeField] private ConversationTargets targets;
        [SerializeField] private MicroMotionProfile profile;

        private ConversationMode mode = ConversationMode.Listen;
        private Vector2 headOffset;
        private Vector2 eyeOffset;
        private Vector2 targetOffset;
        private float nextOffsetChangeTime;
        private float speechEnergy;

        public void Configure(
            Transform configuredCamera,
            Transform configuredChest,
            Transform configuredHead,
            ConversationTargets configuredTargets,
            MicroMotionProfile configuredProfile)
        {
            cameraTransform = configuredCamera;
            chestTransform = configuredChest;
            headTransform = configuredHead;
            targets = configuredTargets;
            profile = configuredProfile != null ? configuredProfile : MicroMotionProfile.CreateDefault();
            ChooseNextOffset();
        }

        public void SetMode(ConversationMode conversationMode)
        {
            mode = conversationMode;
        }

        public void SetSpeechEnergy(float energy)
        {
            speechEnergy = Mathf.Clamp01(energy);
        }

        private void OnEnable()
        {
            ChooseNextOffset();
        }

        private void Update()
        {
            if (targets == null || targets.HeadLookTarget == null || targets.EyeLookTarget == null || profile == null)
            {
                return;
            }

            if (chestTransform == null)
            {
                chestTransform = headTransform != null ? headTransform.parent : transform;
            }

            if (cameraTransform == null && Camera.main != null)
            {
                cameraTransform = Camera.main.transform;
            }

            if (Time.time >= nextOffsetChangeTime)
            {
                ChooseNextOffset();
            }

            var eyeBlend = 1f - Mathf.Exp(-Mathf.Max(0.01f, profile.eyeTargetSmoothing) * Time.deltaTime);
            var headBlend = 1f - Mathf.Exp(-Mathf.Max(0.01f, profile.headTargetSmoothing) * Time.deltaTime);
            eyeOffset = Vector2.Lerp(eyeOffset, targetOffset, eyeBlend);
            headOffset = Vector2.Lerp(headOffset, targetOffset * Mathf.Clamp01(profile.headOffsetScale), headBlend);

            UpdateTarget(
                targets.HeadLookTarget,
                ResolveDesiredLookPosition(targets.LookReferenceSpace, Mathf.Max(profile.headForwardClamp, 0.9f)),
                headOffset,
                targets.LookReferenceSpace,
                profile.headHorizontalBias,
                profile.headVerticalBias,
                Mathf.Max(profile.headForwardClamp, 0.3f),
                Mathf.Max(profile.headHorizontalClamp, 0.02f),
                Mathf.Max(profile.headVerticalClampDown, 0.01f),
                Mathf.Max(profile.headVerticalClampUp, 0.01f),
                headBlend);

            UpdateTarget(
                targets.EyeLookTarget,
                ResolveDesiredLookPosition(targets.LookReferenceSpace, Mathf.Max(profile.eyeForwardClamp, 1.02f)),
                eyeOffset,
                targets.LookReferenceSpace,
                profile.eyeHorizontalBias,
                profile.eyeVerticalBias,
                Mathf.Max(profile.eyeForwardClamp, 0.3f),
                Mathf.Max(profile.eyeHorizontalClamp, 0.02f),
                Mathf.Max(profile.eyeVerticalClampDown, 0.01f),
                Mathf.Max(profile.eyeVerticalClampUp, 0.01f),
                eyeBlend);
        }

        private void ChooseNextOffset()
        {
            if (profile == null)
            {
                return;
            }

            var offsetScale = mode switch
            {
                ConversationMode.Talk => 0.34f + (speechEnergy * 0.06f),
                ConversationMode.Think => 0.62f,
                _ => 0.14f
            };

            var intervalScale = mode switch
            {
                ConversationMode.Talk => 1.65f,
                ConversationMode.Think => 2.1f,
                _ => 3.6f
            };

            targetOffset = new Vector2(
                Random.Range(-profile.lookHorizontalRange, profile.lookHorizontalRange) * offsetScale,
                Random.Range(-profile.lookVerticalRange, profile.lookVerticalRange) * offsetScale);

            if (mode == ConversationMode.Think && Mathf.Abs(targetOffset.x) < profile.lookHorizontalRange * 0.45f)
            {
                targetOffset.x = Mathf.Sign(Random.Range(-1f, 1f)) * profile.lookHorizontalRange * 0.75f;
            }

            var interval = Random.Range(profile.microsaccadeIntervalRange.x, profile.microsaccadeIntervalRange.y);
            nextOffsetChangeTime = Time.time + (interval * intervalScale);
        }

        private void UpdateTarget(
            Transform target,
            Vector3 worldDesiredPosition,
            Vector2 localOffset,
            Transform referenceSpace,
            float horizontalBias,
            float verticalBias,
            float forwardClamp,
            float horizontalClamp,
            float verticalClampDown,
            float verticalClampUp,
            float blend)
        {
            var localSpace = referenceSpace != null ? referenceSpace : chestTransform;
            if (target == null || localSpace == null)
            {
                return;
            }

            var localPosition = localSpace.InverseTransformPoint(worldDesiredPosition);
            localPosition.x += localOffset.x + horizontalBias;
            localPosition.y += localOffset.y + verticalBias;
            localPosition.z = Mathf.Max(localPosition.z, forwardClamp);
            localPosition.x = Mathf.Clamp(localPosition.x, -horizontalClamp, horizontalClamp);
            localPosition.y = Mathf.Clamp(localPosition.y, -verticalClampDown, verticalClampUp);

            var clampedWorldPosition = localSpace.TransformPoint(localPosition);
            target.position = Vector3.Lerp(target.position, clampedWorldPosition, blend);
        }

        private Vector3 ResolveDesiredLookPosition(Transform referenceSpace, float forwardDistance)
        {
            if (referenceSpace != null)
            {
                return referenceSpace.position + referenceSpace.forward * forwardDistance;
            }

            if (cameraTransform != null)
            {
                return cameraTransform.position + cameraTransform.forward * profile.lookLeadDistance;
            }

            var referenceTransform = headTransform != null ? headTransform : transform;
            return referenceTransform.position + referenceTransform.forward * Mathf.Max(forwardDistance, 0.9f);
        }
    }
}
