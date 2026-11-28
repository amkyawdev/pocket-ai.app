MASTER UI/UX DESIGN PROMPT

Project: Pocket Studio

Product: AI Movie Recap & Professional Video Editing Studio

1. DESIGN OBJECTIVE

Transform the existing Pocket Studio Flutter application into a premium, professional AI-powered movie recap and video editing application.

The application should combine:

- AI Automatic Movie Recap
- Professional Video Editing
- Multi-track Timeline
- AI Subtitle Generation and Translation
- Cinematic Motion Effects
- Script Animation
- FFmpeg Video Rendering
- AI Voice and Audio Studio

The UI must feel like a real professional mobile editing application, inspired by the usability and tool density of CapCut, DaVinci Resolve and Adobe Premiere Pro, while maintaining an original Pocket Studio visual identity.

IMPORTANT:
Do not rebuild the entire application.
Do not remove existing features, authentication, project data or architecture.
Inspect the existing Flutter codebase before making changes.
Implement the design directly into the existing application.

2. VISUAL IDENTITY

Create a premium cinematic dark interface.

Color Palette

Background:

- Primary: #080610
- Secondary: #100B1D
- Surface: #171126
- Elevated Surface: #211832

Gradient:

- Violet: #7C3AED
- Purple: #9333EA
- Magenta: #E11D9A
- Pink: #F43F9E
- Electric Blue: #3B82F6

Text:

- Primary: #FFFFFF
- Secondary: #B8AEC9
- Muted: #777087

Borders:

- Subtle purple: #49305F
- Active border: #A855F7

Use gradients selectively for important actions, active states and selected tools.

Design Style

- Premium cinematic appearance
- Dark glass surfaces
- Subtle gradient borders
- Soft neon glow
- Rounded corners
- Minimal visual clutter
- Compact professional controls
- Smooth animations
- Clear visual hierarchy

Typography:

- Inter or equivalent modern sans-serif.
- JetBrains Mono for timecodes, technical values and code.

3. APPLICATION NAVIGATION

Create a consistent application shell.

Desktop / Tablet

- Collapsible left sidebar
- Main content workspace
- Optional right inspector panel

Mobile

- Compact top navigation
- Bottom navigation for primary destinations
- Side drawer for secondary destinations
- Bottom sheets for advanced tools
- Responsive timeline workspace

Navigation:

1. Dashboard
2. Projects
3. Automatic Movie Recap
4. Editing Studio
5. Subtitle Studio
6. Motion Effects
7. Render & Export
8. API Keys & Models
9. Settings
10. About

4. DASHBOARD DESIGN

Create a modern creative workspace.

Header:

- Pocket Studio logo
- Search
- Notifications
- Profile
- Settings shortcut

Main section:

- Welcome message
- New Recap Project button
- Import Video button
- Continue Editing button

Recent Projects:

- Video thumbnail
- Project title
- Duration
- Last modified
- Processing status
- More actions

Quick Tools:

- AI Recap
- Video Editor
- Subtitle Translator
- Motion Effects
- Script Animation
- Video Renderer

Use a responsive project card layout.

5. AUTOMATIC MOVIE RECAP

Create a dedicated cinematic workspace.

Recap Dashboard

- New Recap Project
- Recent Recaps
- Saved Projects
- Processing Queue
- Exported Videos

Video Import

Design a large media import area.

Support UI for:

- MP4
- MOV
- AVI
- MKV
- Other verified formats

Import methods:

- Local Video Upload
- YouTube URL
- TikTok URL

Show:

- Video thumbnail
- Duration
- Resolution
- File size
- Codec

Do not display unsupported import capabilities as functional.

AI Analysis

Create a processing dashboard with:

- Scene Detection
- Important Moment Detection
- Story Timeline
- Scene Classification
- Character/Object Recognition where supported

Display:

- Processing stages
- Real progress
- Scene thumbnails
- Timestamp
- Selected scenes
- Analysis results

Recap Script Editor

Create a professional script-writing workspace.

Layout:

- Script editor
- Scene mapping panel
- Timeline tab
- Narration preview
- Word count
- Regenerate section button
- Save script

Use editable paragraph cards with scene references.

6. PROFESSIONAL VIDEO EDITOR

This is one of the most important screens.

Design a compact, professional mobile editing interface.

Main Layout

Top Toolbar:

- Back
- Project name
- Undo
- Redo
- Save
- Preview
- Export

Video Preview:

- Large preview canvas
- Play / Pause
- Timecode
- Aspect ratio selector
- Fullscreen preview

Timeline:

- Time ruler
- Video track
- Subtitle track
- Audio track
- Narration track
- Playhead
- Timeline zoom
- Clip selection

Editing Tools

Use compact icon buttons with labels.

Tools:

- Media
- Cut
- Split
- Trim
- Crop
- Rotate
- Text
- Audio
- Voiceover
- Subtitles
- Speed
- Filters
- Effects
- Transitions
- Color
- Animation

The editor should use a professional high-density layout.

Do not use oversized buttons that waste screen space.

7. SUBTITLE STUDIO

Create a dedicated subtitle editor.

Features:

- Import SRT
- Import VTT
- Export SRT
- Export VTT
- Edit subtitle text
- Edit start/end timestamps
- Add and delete subtitle cues
- AI Translation
- Language selection
- Animated subtitle presets

Subtitle customization:

- Font
- Font size
- Text color
- Background color
- Background opacity
- Outline
- Shadow
- Position
- Animation

Include a live preview.

8. MOTION EFFECTS LIBRARY

Create a visual effects browser.

Categories:

Basic:

- Zoom In
- Zoom Out
- Slow Zoom
- Camera Pan
- Shake

Cinematic:

- Motion Blur
- Film Grain
- Vignette
- Light Leak
- Color Grading

Transitions:

- Flash
- Glitch
- RGB Split

Typography:

- Fade In
- Slide In
- Typewriter
- Scale Animation

Subtitle:

- Pop
- Fade
- Slide
- Highlight

Each effect card should include:

- Preview thumbnail
- Effect name
- Selected state
- Apply action

Inspector:

- Intensity
- Duration
- Start Time
- End Time
- Keyframes
- Effect stacking

Only expose controls supported by the actual rendering engine.

9. VOICE & AUDIO STUDIO

Create a professional audio workspace.

Include:

- Voice selection
- Language selection
- Narration speed
- Volume
- Background music
- Audio waveform
- Audio synchronization
- Voice preview

Use compact cards and waveform visualizations.

10. RENDER & EXPORT

Create a dedicated export workspace.

Settings:

- Aspect Ratio: 9:16, 16:9, 1:1, 4:5
- Resolution: 720p, 1080p, 4K where supported
- FPS: 24, 30, 60 where supported
- Format: MP4
- Codec: H.264 / H.265 where supported
- Subtitle inclusion
- Logo / Watermark
- Audio quality

Render Interface:

- Video preview
- Render progress
- Estimated remaining time where available
- Cancel
- Retry
- Save
- Share

Never fake rendering progress or expose unsupported options.

11. SETTINGS DESIGN

Create a clean settings interface.

Sections:

- Appearance
- Light / Dark / System
- Application Language
- Automatic System Prompt
- Recap Skill Script
- Recap Skill JSON
- API Keys
- Recap Model
- Storage Permissions
- Account
- Privacy

Use clear setting cards and editable forms.

12. API KEYS & AI MODELS

Design provider cards for:

- Gemini
- Claude
- MiniMax
- OpenAI
- Groq

Each card:

- Provider logo or original icon
- API key configuration
- Model selector
- Connection status
- Test connection

Never reveal stored API keys after saving.

13. COMPONENT DESIGN SYSTEM

Create reusable Flutter components:

- GradientButton
- GlassCard
- NeonBorderCard
- CompactToolButton
- ProjectCard
- VideoThumbnail
- TimelineTrack
- TimelineClip
- AudioWaveform
- SubtitleCueCard
- EffectCard
- ProviderCard
- StatusBadge
- ProcessingIndicator
- EmptyState
- ErrorState
- ResponsiveSideMenu

All components must share consistent design tokens.

14. ANIMATIONS & INTERACTIONS

Use subtle animations:

- Page transitions
- Button press feedback
- Card selection
- Tab transitions
- Bottom sheet animation
- Progress animation
- Timeline interactions

Avoid excessive animations that reduce editing performance.

15. RESPONSIVE DESIGN

Optimize for:

- Android phones
- Android tablets
- iOS-compatible layouts where configured

Ensure:

- Keyboard-aware layouts
- Safe areas
- Scrollable tool panels
- Touch-friendly timeline
- Adaptive side panels
- No horizontal overflow
- Readable text at mobile sizes

16. IMPLEMENTATION RULES

1. Inspect the existing Flutter project.
2. Reuse the current architecture and design tokens where appropriate.
3. Create a consistent Pocket Studio design system.
4. Implement reusable components.
5. Integrate all screens into existing navigation.
6. Connect controls to real application state.
7. Preserve all existing features and authentication.
8. Do not create decorative fake functionality.
9. Do not use fake processing results.
10. Test layouts on Android screen sizes.
11. Run Flutter formatting, analysis and tests.
12. Fix UI overflow and navigation issues.

FINAL DESIGN GOAL

Pocket Studio must look and feel like a premium AI-powered cinematic editing studio.

The final UI should combine:

- CapCut-like mobile editing usability
- Professional timeline organization
- AI movie recap automation
- Cinematic visual effects
- Advanced subtitle editing
- Professional rendering controls

Prioritize usability, compact tool density, visual consistency and real functionality over decorative design.

Implement the design directly in the existing Pocket Studio application and provide screenshots of the completed screens.