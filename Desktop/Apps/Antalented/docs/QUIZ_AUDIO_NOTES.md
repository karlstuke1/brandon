# Quiz Audio Notes

This quiz audio pass feels less predictable because it uses:

- Variant pools instead of a single fixed sound per event.
- No immediate repeats for multi-variant cue families.
- Cooldowns on intros and shadow stingers.
- Slight rate and volume jitter on one-shots.
- Hesitation-sensitive selection logic after `3.5s`.
- Rare milestone accents plus low-probability late-quiz shadow accents.
- Occasional silence because question intros only fire most of the time.

Likely extension points later:

- `OnboardingView`
- `AnalysisView`
- `ImageRevealView`
- `ResultRevealView`
