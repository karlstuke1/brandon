# Quiz Audio Manifest

## Folder Tree

```text
Antalented/
└── Resources/
    └── Audio/
        ├── Ambient/
        │   └── quiz_bed_01.m4a
        ├── Stingers/
        │   ├── quiz_stinger_shadow_01.wav
        │   ├── quiz_stinger_shadow_02.wav
        │   └── quiz_stinger_shadow_03.wav
        └── UI/
            ├── quiz_advance_01.wav
            ├── quiz_advance_02.wav
            ├── quiz_intro_cold_01.wav
            ├── quiz_intro_cold_02.wav
            ├── quiz_intro_cold_03.wav
            ├── quiz_intro_glitch_01.wav
            ├── quiz_intro_glitch_02.wav
            ├── quiz_intro_glitch_03.wav
            ├── quiz_intro_shadow_01.wav
            ├── quiz_intro_shadow_02.wav
            ├── quiz_intro_shadow_03.wav
            ├── quiz_intro_warm_01.wav
            ├── quiz_intro_warm_02.wav
            ├── quiz_intro_warm_03.wav
            ├── quiz_select_cold_01.wav
            ├── quiz_select_cold_02.wav
            ├── quiz_select_cold_03.wav
            ├── quiz_select_glitch_01.wav
            ├── quiz_select_glitch_02.wav
            ├── quiz_select_glitch_03.wav
            ├── quiz_select_shadow_01.wav
            ├── quiz_select_shadow_02.wav
            ├── quiz_select_shadow_03.wav
            ├── quiz_select_slow_cold_01.wav
            ├── quiz_select_slow_glitch_01.wav
            ├── quiz_select_slow_shadow_01.wav
            ├── quiz_select_slow_warm_01.wav
            ├── quiz_select_warm_01.wav
            ├── quiz_select_warm_02.wav
            └── quiz_select_warm_03.wav
```

## Bank Aesthetic

- `cold`: glassy / precise / biometric / restrained
- `warm`: low-end / heavy / resilient / grounded
- `glitch`: airy / digital / cognitive / tense
- `shadow`: ominous / dark / luxury-noir / minimal

## Exact Filenames

### UI intros

- `quiz_intro_cold_01.wav`
- `quiz_intro_cold_02.wav`
- `quiz_intro_cold_03.wav`
- `quiz_intro_warm_01.wav`
- `quiz_intro_warm_02.wav`
- `quiz_intro_warm_03.wav`
- `quiz_intro_glitch_01.wav`
- `quiz_intro_glitch_02.wav`
- `quiz_intro_glitch_03.wav`
- `quiz_intro_shadow_01.wav`
- `quiz_intro_shadow_02.wav`
- `quiz_intro_shadow_03.wav`

### UI selections

- `quiz_select_cold_01.wav`
- `quiz_select_cold_02.wav`
- `quiz_select_cold_03.wav`
- `quiz_select_warm_01.wav`
- `quiz_select_warm_02.wav`
- `quiz_select_warm_03.wav`
- `quiz_select_glitch_01.wav`
- `quiz_select_glitch_02.wav`
- `quiz_select_glitch_03.wav`
- `quiz_select_shadow_01.wav`
- `quiz_select_shadow_02.wav`
- `quiz_select_shadow_03.wav`

### Slow selections

- `quiz_select_slow_cold_01.wav`
- `quiz_select_slow_warm_01.wav`
- `quiz_select_slow_glitch_01.wav`
- `quiz_select_slow_shadow_01.wav`

### Advance

- `quiz_advance_01.wav`
- `quiz_advance_02.wav`

### Stingers

- `quiz_stinger_shadow_01.wav`
- `quiz_stinger_shadow_02.wav`
- `quiz_stinger_shadow_03.wav`

### Ambient

- `quiz_bed_01.m4a`

## Free And Easy Sources

- Kenney UI Audio
- Mixkit
- Pixabay
- Freesound (CC0 only)

## AI Generation Prompts

- "Short cinematic UI ping, cold biometric scanner tone, glassy transient, restrained tail, premium iOS onboarding sound, no melody, 180ms."
- "Low-end resilient confirmation hit, warm and grounded, muted impact with subtle sub bloom, luxury app UX, 220ms, minimal and clean."
- "Airy digital cognition tick, tense but elegant, micro-glitch texture, sparse transient, high-end interface cue, 140ms."
- "Ominous noir stinger, dark minimal luxury feel, soft metallic swell into a precise hit, not horror, 450ms."
- "Shadowy selection cue, intimate and premium, low pulse with filtered air hiss, restrained menace, 200ms."
- "Cold intro accent, biometric scan startup, faint shimmer plus focused click, cinematic but subtle, 300ms."
- "Looping ambient bed for psychological quiz, cinematic low drone, sparse pulse, slight air and distant texture, premium ominous restraint, 45 seconds."

## ffmpeg Examples

Normalize short one-shots to `.wav`:

```bash
ffmpeg -i input.wav -af "highpass=f=40,lowpass=f=16000,loudnorm=I=-18:TP=-1.5:LRA=7" -ar 48000 -ac 2 output.wav
```

Normalize and compress ambience to `.m4a`:

```bash
ffmpeg -i input.wav -af "highpass=f=30,lowpass=f=15000,acompressor=threshold=-20dB:ratio=2.5:attack=20:release=180,loudnorm=I=-24:TP=-2:LRA=6" -c:a aac -b:a 192k output.m4a
```

Trim silence from one-shots:

```bash
ffmpeg -i input.wav -af "silenceremove=start_periods=1:start_silence=0.02:start_threshold=-45dB:stop_periods=1:stop_silence=0.05:stop_threshold=-45dB" output_trimmed.wav
```
