using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    [Serializable]
    public struct ConversationHandPose
    {
        public string poseId;
        public Transform leftHand;
        public Transform rightHand;
        public Transform leftHint;
        public Transform rightHint;
    }

    public sealed class ConversationTargets : MonoBehaviour
    {
        [SerializeField] private Transform lookReferenceSpace;
        [SerializeField] private Transform headLookTarget;
        [SerializeField] private Transform eyeLookTarget;
        [SerializeField] private Transform leftHandTarget;
        [SerializeField] private Transform rightHandTarget;
        [SerializeField] private Transform leftHandHint;
        [SerializeField] private Transform rightHandHint;
        [SerializeField] private ConversationHandPose[] handPoses = Array.Empty<ConversationHandPose>();

        public Transform LookReferenceSpace => lookReferenceSpace;
        public Transform HeadLookTarget => headLookTarget;
        public Transform EyeLookTarget => eyeLookTarget;
        public Transform LeftHandTarget => leftHandTarget;
        public Transform RightHandTarget => rightHandTarget;
        public Transform LeftHandHint => leftHandHint;
        public Transform RightHandHint => rightHandHint;

        public void Configure(
            Transform configuredLookReferenceSpace,
            Transform configuredHeadLookTarget,
            Transform configuredEyeLookTarget,
            Transform configuredLeftHandTarget,
            Transform configuredRightHandTarget,
            Transform configuredLeftHandHint,
            Transform configuredRightHandHint,
            ConversationHandPose[] configuredHandPoses)
        {
            lookReferenceSpace = configuredLookReferenceSpace;
            headLookTarget = configuredHeadLookTarget;
            eyeLookTarget = configuredEyeLookTarget;
            leftHandTarget = configuredLeftHandTarget;
            rightHandTarget = configuredRightHandTarget;
            leftHandHint = configuredLeftHandHint;
            rightHandHint = configuredRightHandHint;
            handPoses = configuredHandPoses ?? Array.Empty<ConversationHandPose>();
        }
    }
}
