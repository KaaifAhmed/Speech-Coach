# TalkingBud — Flutter Design System & Implementation Specification

**Version:** 1.0  
**Product:** TalkingBud  
**Platform:** Flutter (iOS and Android)  
**Design Direction:** Premium Human-First / Modern Lifestyle  
**Primary Typeface:** Plus Jakarta Sans  
**Design Philosophy:** Human connection meets thoughtful technology.

---

# 1. PROJECT OBJECTIVE

Implement a comprehensive, reusable Flutter design system for TalkingBud.

TalkingBud is an AI-powered English-speaking companion. Learners have live voice conversations with realistic human AI partners, receive occasional supportive language feedback, and review their progress over time.

The application must feel like a premium human-centered social/lifestyle product rather than a traditional educational application.

The design system must establish a consistent visual language across:

1. Onboarding and authentication.
2. Home/dashboard.
3. Conversation partner selection.
4. Live voice conversation.
5. In-conversation coaching.
6. Conversation recap.
7. Progress and analytics.
8. Learner profile and settings.

**Important:** This task concerns the reusable design system and UI implementation. Do not rewrite the existing AI conversation functionality, backend, voice infrastructure, or application architecture unnecessarily.

Preserve existing functional integrations.

---

# 2. BRAND FOUNDATION

## 2.1 Brand identity

**Brand name:** TalkingBud

**Primary tagline:** A friend to talk to. A partner to grow with.

**Secondary tagline:** Speak freely. Grow naturally.

### Brand personality

- Human
- Warm
- Approachable
- Intelligent
- Supportive
- Calm
- Premium
- Trustworthy

### Design principles

1. Human first: Realistic human avatars and natural photography should dominate the experience.
2. Minimalism: Avoid unnecessary visual elements and excessive information.
3. Warmth: Use soft backgrounds, natural colors, generous spacing, and rounded surfaces.
4. Clarity: Every screen should have a clear primary action.
5. Consistency: Shared components must look and behave consistently.
6. Encouragement: Learning progress should feel positive, never intimidating.
7. Restraint: Avoid excessive animations, gradients, shadows, badges, and decorative elements.

The application should never look like a children's learning game, a corporate dashboard, or a generic AI chatbot.

---

# 3. COLOR SYSTEM

All colors must be defined centrally. Never scatter raw hexadecimal color values throughout widgets.

## 3.1 Official brand palette

| Color | HEX | Primary usage |
|---|---|---|
| Forest Teal | #245D56 | Primary brand, buttons, actions |
| Soft Sage | #A8C9B8 | Secondary brand, highlights |
| Warm Ivory | #F5F0E8 | Main background |
| Terracotta | #D99578 | Warm accents |
| Charcoal | #303B38 | Text and headings |
| Sand | #E8E1D6 | Secondary surfaces |

## 3.2 Semantic colors

Create additional semantic colors for application states.

| Token | HEX | Usage |
|---|---|---|
| Success | #347A59 | Positive feedback |
| Success Background | #E7F1E9 | Positive feedback surfaces |
| Warning | #B87936 | Warnings and attention |
| Warning Background | #F7EEDF | Warning surfaces |
| Error | #B94B46 | Errors and destructive actions |
| Error Background | #F8E9E6 | Error surfaces |
| Information | #4D91A9 | Informational elements |
| Information Background | #E8F1F4 | Information surfaces |

These semantic colors supplement, rather than replace, the brand palette.

## 3.3 Surface colors

Define these reusable surface tokens:

- background: Warm Ivory (#F5F0E8)
- surface: White (#FFFFFF)
- surfaceSecondary: Sand (#E8E1D6)
- surfaceSubtle: #F0ECE4
- surfaceBrand: #E7F0EB
- surfaceDark: Forest Teal (#245D56)

## 3.4 Text colors

- primary: Charcoal (#303B38)
- secondary: #65716C
- tertiary: #89928D
- inverse: #FFFFFF
- brand: Forest Teal (#245D56)
- disabled: #A3AAA5

Use Charcoal for primary body text.

Do not use Soft Sage or Terracotta for small text on Warm Ivory because their contrast may be insufficient.

## 3.5 Opacity conventions

Use opacity variants consistently:

- Disabled elements: 38% opacity.
- Subtle borders: 50% opacity.
- Decorative backgrounds: 15–25% opacity.
- Pressed surfaces: use explicit state colors rather than applying arbitrary opacity.

## 3.6 Color implementation

Implement a centralized `AppColors` class and semantic theme extensions.

Example structure:

- AppColors.primary
- AppColors.secondary
- AppColors.background
- AppColors.surface
- AppColors.textPrimary
- AppColors.textSecondary
- AppColors.success
- AppColors.warning
- AppColors.error

Use ThemeExtension where necessary for custom semantic and component-specific colors.

---

# 4. TYPOGRAPHY SYSTEM

## 4.1 Typeface

Primary: Plus Jakarta Sans.

Optional display typeface: DM Serif Display.

Use Plus Jakarta Sans for all application UI. DM Serif Display is reserved for occasional editorial marketing content, not ordinary application controls.

## 4.2 Font weights

- Regular: 400
- Medium: 500
- SemiBold: 600
- Bold: 700
- ExtraBold: 800

## 4.3 Type scale

All sizes are in logical pixels (Flutter sp conventions).

| Style | Size | Weight | Usage |
|---|---:|---|---|
| Display Large | 36 | Bold | Major onboarding headlines |
| Display Medium | 32 | Bold | Large marketing-style headings |
| H1 | 28 | Bold | Main screen titles |
| H2 | 24 | SemiBold | Section titles |
| H3 | 20 | SemiBold | Card titles |
| H4 | 18 | SemiBold | Subsection titles |
| Body Large | 16 | Regular | Main body text |
| Body Medium | 14 | Regular | Secondary body text |
| Body Small | 12 | Regular | Supporting information |
| Label Large | 14 | SemiBold | Button labels |
| Label Medium | 12 | SemiBold | Small labels |
| Caption | 11 | Medium | Metadata |

## 4.4 Line heights

Recommended:

- Display: 1.15
- Headings: 1.25
- Body: 1.5
- Captions: 1.4

## 4.5 Typography rules

- Avoid excessive bold text.
- Use sentence case rather than all-uppercase headings.
- Prefer short, friendly headings.
- Do not use multiple font families in a single UI component.
- Allow text to scale with system accessibility settings.
- Avoid fixed-height text containers that clip enlarged text.

Implement all typography through a centralized `AppTypography` class and Flutter `TextTheme`.

---

# 5. SPACING AND LAYOUT SYSTEM

Use an 8-point spacing system.

## 5.1 Spacing tokens

| Token | Value |
|---|---:|
| xxs | 2px |
| xs | 4px |
| sm | 8px |
| md | 12px |
| base | 16px |
| lg | 20px |
| xl | 24px |
| 2xl | 32px |
| 3xl | 40px |
| 4xl | 48px |
| 5xl | 64px |

Prefer multiples of 4, with 8 as the primary spacing rhythm.

## 5.2 Screen padding

- Standard horizontal screen padding: 20px.
- Compact screen padding: 16px.
- Large screen padding: 24px.
- Standard vertical section spacing: 24px.
- Card internal padding: 16px.
- Large feature card padding: 20px.

## 5.3 Responsive layout

Support different mobile screen sizes.

Use:
- MediaQuery for screen dimensions and text scaling.
- LayoutBuilder for responsive component layouts.
- SafeArea for system UI boundaries.
- Flexible and Expanded instead of rigid positioning.
- SingleChildScrollView or CustomScrollView where appropriate.

The UI must not rely on hardcoded screen widths or absolute positioning for ordinary layouts.

Support portrait orientation as the primary experience.

For tablets, constrain content width and use larger layouts rather than stretching mobile components indefinitely.

---

# 6. BORDER RADIUS AND SHAPES

Use rounded but controlled geometry.

| Component | Radius |
|---|---:|
| Small badges | 8px |
| Text inputs | 12px |
| Buttons | 14px |
| Standard cards | 18px |
| Large cards | 22px |
| Modal sheets | 24px top corners |
| Avatar | Circular |
| Conversation feature panels | 24px |

Avoid excessive pill-shaped UI elements except for small tags and selected controls.

The overall appearance should remain sophisticated.

---

# 7. BORDERS AND SHADOWS

## 7.1 Borders

Use subtle borders instead of heavy outlines.

- Standard border: 1px, #E8E1D6.
- Focus border: 2px, Forest Teal.
- Selected border: 1.5px, Forest Teal.
- Divider: 1px, #E8E1D6.

## 7.2 Shadows

Use very subtle shadows.

Recommended:
- Standard card: 0px horizontal, 3px vertical, 12px blur, 4% black opacity.
- Elevated modal: 0px horizontal, 8px vertical, 24px blur, 10% black opacity.

Do not apply shadows to every component.

Prefer elevation through background contrast and spacing.

---

# 8. BUTTON SYSTEM

Create reusable button components.

## 8.1 Primary button

- Background: Forest Teal.
- Text: White.
- Height: 52px.
- Radius: 14px.
- Label: 14–16px SemiBold.
- Horizontal padding: 20px.

Use for the most important action on a screen.

Examples:
- Start conversation.
- Continue.
- Got it.
- Save changes.

## 8.2 Secondary button

- Background: Soft Sage or a suitable pale brand surface.
- Text: Forest Teal.
- Height: 48–52px.
- Radius: 14px.

## 8.3 Outlined button

- Background: Transparent.
- Border: 1px Sand.
- Text: Charcoal.
- Height: 48–52px.

## 8.4 Text button

- Transparent background.
- Forest Teal text.
- No unnecessary borders.

## 8.5 Icon button

- Minimum touch target: 44x44px.
- Standard visual size: 40–44px.
- Rounded container where appropriate.

## 8.6 Button states

Every button must implement:

- Default
- Pressed
- Disabled
- Loading
- Focused

Do not create separate custom button styling for each screen.

Implement reusable `PrimaryButton`, `SecondaryButton`, `OutlinedButton`, and `IconActionButton` components.

---

# 9. INPUT SYSTEM

Create consistent input components.

## 9.1 Text fields

- Height: 52–56px.
- Background: White.
- Border: 1px Sand.
- Radius: 12px.
- Text: 14–16px.
- Horizontal padding: 16px.
- Hint text: Tertiary text color.

Focused state:
- Border: 2px Forest Teal.
- No strong glow.

Error state:
- Border: Error color.
- Error message beneath the field.
- Clear, concise error wording.

## 9.2 Input types

Support:
- Standard text field.
- Email.
- Password.
- Search.
- Multiline input.

## 9.3 Selection controls

Create reusable:
- Radio selection.
- Checkbox.
- Toggle switch.
- Segmented control.
- Dropdown selection.

Selected controls should use Forest Teal.

---

# 10. CARD SYSTEM

Cards are a central part of the TalkingBud interface.

Create reusable card primitives.

## 10.1 Standard card

- Background: White.
- Radius: 18px.
- Padding: 16px.
- Border: Optional subtle Sand border.
- Shadow: Minimal.

## 10.2 Brand card

- Background: Pale Sage or a very light brand surface.
- Radius: 18px.
- Padding: 16–20px.

## 10.3 Feature card

- Background: Warm Ivory or White.
- Radius: 22px.
- Padding: 20px.
- Used for primary feature sections.

## 10.4 Feedback card

- Background: Appropriate semantic background.
- Radius: 16px.
- Padding: 16px.
- Includes icon, heading, and supporting content.

## 10.5 Card rules

- Avoid excessive nesting.
- Do not put a card inside another card without a clear reason.
- Keep text concise.
- Use consistent internal spacing.

---

# 11. AVATAR DESIGN SYSTEM

The human avatars are a defining part of TalkingBud.

Do not replace them with cartoon characters, illustrations, emojis, or abstract AI orbs.

## 11.1 Initial conversation partners

The initial character concepts are:

### Alex
Personality: Relaxed, curious, informal.

### Emma
Personality: Warm, patient, encouraging.

### Jordan
Personality: Thoughtful, articulate, professional.

These names and personas should be represented through configuration data, not hardcoded into individual widgets.

## 11.2 Avatar photography standards

- Photorealistic human portraits.
- Natural facial features and realistic skin texture.
- Head-and-shoulders framing.
- Eye-level camera angle.
- Soft natural lighting.
- Warm, neutral or softly blurred backgrounds.
- Consistent photography treatment.
- Natural expressions.

## 11.3 Avatar component sizes

| Variant | Size |
|---|---:|
| Small | 36px |
| Medium | 48px |
| Large | 72px |
| Profile | 96px |
| Conversation | Responsive, typically 220–300px |
| Selection card | 100–140px |

Conversation portraits should use a suitable circular or softly rounded presentation, depending on the screen design.

## 11.4 Avatar component API

Implement a reusable `PartnerAvatar` component accepting:

- image
- name
- size
- shape
- isActive
- isSpeaking
- isListening
- showStatus

Do not hardcode avatar images into the component.

Support loading placeholders and fallback images.

## 11.5 Avatar animation states

Support:
- Idle
- Listening
- Speaking
- Processing
- Disconnected

Use subtle indicators, not exaggerated facial or body animation.

The actual lip-sync or talking animation should integrate with the existing avatar implementation rather than being simulated with unrelated decorative animations.

---

# 12. ICONOGRAPHY

Use one consistent icon family throughout the application.

Recommended: Lucide icons or an equivalent consistent outline icon set.

Characteristics:
- Rounded strokes.
- Minimal visual weight.
- Consistent 1.8–2px stroke weight.
- No mixing of filled, outlined, and illustrated styles without a clear reason.

Standard icon sizes:
- Small: 16px
- Medium: 20px
- Large: 24px
- Feature: 28–32px

Use icons for:
- Navigation
- Microphone
- Audio
- Settings
- Profile
- Progress
- Feedback
- Conversation controls

Avoid unnecessary decorative icons.

---

# 13. ANIMATION AND INTERACTION SYSTEM

Animations should feel calm, responsive, and natural.

## 13.1 Duration tokens

| Animation | Duration |
|---|---:|
| Micro interaction | 120ms |
| Button transition | 150ms |
| Card transition | 200ms |
| Modal transition | 250ms |
| Page transition | 300ms |
| Avatar state transition | 250ms |

## 13.2 Motion principles

- Prefer easeInOut curves.
- Avoid bouncing animations.
- Avoid excessive scaling.
- Avoid distracting continuous motion.
- Use opacity and subtle positional transitions.
- Respect reduced-motion accessibility settings.

## 13.3 Voice interaction states

The conversation experience requires clear states.

### Listening
- Subtle microphone activation.
- Calm waveform animation.
- Clear listening label or visual cue.

### Processing
- Minimal loading indicator.
- Keep the avatar visible.
- Avoid a full-screen loading interruption.

### Speaking
- Avatar enters speaking state.
- Audio waveform animates.
- Use a subtle active indicator.

### Disconnected
- Show a clear reconnect or retry action.
- Avoid silently failing.

Animations must reflect actual voice system state. Do not play speaking animations while the AI is not speaking.

---

# 14. NAVIGATION SYSTEM

Use a simple bottom navigation bar.

Recommended initial destinations:

1. Home
2. Progress
3. Profile

The conversation experience should be launched from the Home screen, not necessarily represented as a permanent bottom navigation destination.

## Bottom navigation styling

- Background: Warm Ivory or White.
- Selected icon: Forest Teal.
- Selected label: Forest Teal.
- Unselected icon: Secondary text.
- Height: Approximately 64–72px, excluding system safe area.
- Minimal top divider or subtle elevation.

Avoid excessive navigation destinations.

---

# 15. SCREEN-SPECIFIC DESIGN STANDARDS

The design system must support the following product screens.

## 15.1 Home / Dashboard

Purpose: Welcome the learner and make starting a conversation effortless.

Elements:
- Friendly greeting.
- Selected or suggested conversation partner.
- Prominent Start Conversation CTA.
- Suggested topics.
- Recent conversations.
- Small progress summary.

Visual hierarchy:
1. Greeting.
2. Conversation partner.
3. Start conversation.
4. Suggested topics.
5. Recent activity.

Keep the main action prominent.

## 15.2 Conversation partner selection

Elements:
- Screen heading.
- Partner portrait.
- Partner name.
- Short personality description.
- Optional conversational style or accent information.
- Selection state.
- Continue button.

Use natural portrait cards with consistent cropping.

Do not overcrowd the screen with technical information.

## 15.3 Live conversation

This is the most important screen in the application.

Visual hierarchy:
1. Human avatar.
2. Conversation partner's name and status.
3. Current conversation context.
4. Live voice activity.
5. Microphone control.
6. Secondary controls.

The screen should feel immersive.

Use a warm, minimal background.

The human avatar should occupy a substantial part of the available screen.

Controls should include only what is necessary:
- Microphone / mute.
- End conversation.
- Optional transcript or keyboard mode.
- Optional audio output control.

Do not turn the conversation screen into a traditional chat interface.

The avatar and voice interaction must remain the central experience.

## 15.4 Coaching feedback

Feedback must not feel like a formal examination.

Use a compact coaching card containing:

- Small contextual icon.
- A short heading such as "A small improvement".
- Original phrase.
- Suggested correction.
- Brief explanation, only when useful.

Use:
- Soft neutral or sage backgrounds.
- Forest Teal for corrected phrases.
- Terracotta only for occasional highlights.

Feedback must be dismissible where appropriate.

Do not show too many corrections simultaneously.

## 15.5 Conversation recap

Required recap sections:

### What you did well
Positive observation about the learner's communication.

### Something to improve
One or more selected language improvements.

### Your next focus
A suggested learning focus for future conversations.

Use distinct cards with simple icons.

Do not use numerical grades, red error indicators, or harsh performance labels unless a future product requirement explicitly introduces them.

## 15.6 Progress dashboard

Purpose: Help learners understand their development over time.

Possible components:
- Total conversations.
- Speaking activity.
- Conversation duration.
- Recurring language patterns.
- Strengths.
- Suggested next focus.

Charts must be clean and understated.

Use Forest Teal as the primary chart color and Soft Sage for supporting data.

Avoid presenting more detected mistakes as evidence of worse performance.

Interpret progress alongside the amount of speaking practice.

## 15.7 Profile and settings

Include:
- Profile information.
- Native language.
- Target language.
- Proficiency level.
- Feedback preferences.
- Avatar preferences.
- Privacy and data controls.
- Account settings.

Use simple grouped settings cards.

---

# 16. FEEDBACK COMPONENT SYSTEM

Create a reusable feedback component that supports four categories:

1. Grammar
2. Vocabulary
3. Naturalness
4. Communication clarity

Each feedback item should support:

- Category.
- Original phrase.
- Suggested phrase.
- Short explanation.
- Optional severity or priority if later required.
- Dismissal state.

Do not force a correction to appear in every conversation turn.

The component should accommodate both corrections and optional naturalness suggestions.

---

# 17. LOADING, EMPTY AND ERROR STATES

Every major screen must have designed states for:

### Loading
- Use subtle skeleton placeholders.
- Avoid large blocking spinners.
- Maintain layout stability.

### Empty
- Friendly explanatory text.
- One clear next action.
- Minimal illustration if appropriate.

### Error
- Concise explanation.
- Retry action where applicable.
- Do not expose technical errors to the learner.

### Offline
- Clearly indicate connection problems.
- Preserve relevant screen state where possible.
- Provide a retry mechanism.

### Permission denied
- Explain why microphone permission is required.
- Provide a clear way to open settings.

---

# 18. ACCESSIBILITY

Accessibility is part of the design system.

Requirements:

- Respect system text scaling.
- Minimum touch target: 44x44 logical pixels.
- Sufficient text/background contrast.
- Semantic labels for icon-only controls.
- Screen-reader support.
- Clear focus states.
- Do not communicate states through color alone.
- Respect reduced-motion preferences.
- Support dynamic content without clipping.

Use approximately WCAG AA contrast as the target for text and important interactive elements.

---

# 19. DARK MODE

Dark mode is not required for the first implementation milestone, but the architecture should support it.

Do not simply invert existing colors.

Define a separate semantic dark palette.

Suggested starting points:
- Background: #172622
- Surface: #21332E
- Primary: #A8C9B8
- Secondary: #78A997
- Text primary: #F5F0E8
- Text secondary: #B8C5BD

Keep the light theme as the default.

---

# 20. FLUTTER IMPLEMENTATION ARCHITECTURE

Create a centralized design system rather than styling widgets independently.

Suggested structure:

lib/
  core/
    theme/
      app_colors.dart
      app_typography.dart
      app_spacing.dart
      app_radii.dart
      app_shadows.dart
      app_theme.dart
      app_theme_extension.dart

  shared/
    widgets/
      buttons/
        primary_button.dart
        secondary_button.dart
        outlined_button.dart
        icon_action_button.dart

      cards/
        app_card.dart
        feature_card.dart
        feedback_card.dart

      inputs/
        app_text_field.dart
        app_search_field.dart
        app_dropdown.dart

      avatars/
        partner_avatar.dart
        avatar_status_indicator.dart

      feedback/
        coaching_card.dart
        correction_card.dart

      indicators/
        app_loading_indicator.dart
        app_progress_indicator.dart
        status_indicator.dart

      navigation/
        app_bottom_navigation.dart

      typography/
        app_text.dart

  features/
    home/
      widgets/

    partners/
      widgets/

    conversation/
      widgets/

    recap/
      widgets/

    progress/
      widgets/

    profile/
      widgets/

## Architecture rules

1. All reusable design tokens must live in `core/theme`.
2. All reusable visual components must live in `shared/widgets`.
3. Feature-specific composition belongs inside the relevant feature.
4. Avoid duplicate component implementations.
5. Use composition rather than deeply inherited custom widget hierarchies.
6. Keep visual components separate from backend and business logic.
7. Do not introduce a new state-management framework solely for styling.
8. Preserve the application's existing state management and navigation approach unless there is a clear technical reason to change it.

---

# 21. FLUTTER THEME IMPLEMENTATION

Implement a centralized ThemeData configuration.

Requirements:

- Material 3 enabled.
- Custom ColorScheme.
- Custom TextTheme.
- Custom filled button theme.
- Custom outlined button theme.
- Custom text button theme.
- Custom input decoration theme.
- Custom card theme.
- Custom bottom navigation theme.
- Custom dialog and bottom sheet theme.
- Consistent icon theme.

Use ThemeExtension for tokens not represented by Flutter's standard theme properties.

Widgets should obtain styling from the active theme rather than hardcoded colors.

## Recommended packages

Use existing project dependencies whenever possible.

Potential additions, only when necessary:

- google_fonts: For Plus Jakarta Sans and optional DM Serif Display.
- flutter_svg: For SVG logo assets.
- lucide_icons_flutter or an equivalent Lucide package: For consistent icons.
- cached_network_image: For remotely hosted avatar images, if required.
- shimmer: For skeleton loading, if needed.

Do not install packages unnecessarily.

If fonts are bundled locally, prefer local assets over runtime font downloads.

---

# 22. DESIGN SYSTEM COMPONENT API

Create consistent component interfaces.

Examples:

### PrimaryButton

Properties:
- label
- onPressed
- isLoading
- isEnabled
- leadingIcon
- trailingIcon
- fullWidth
- height

### AppCard

Properties:
- child
- padding
- backgroundColor
- borderRadius
- border
- onTap

### PartnerAvatar

Properties:
- image
- name
- size
- shape
- isSpeaking
- isListening
- showStatus

### CoachingCard

Properties:
- category
- originalText
- suggestedText
- explanation
- onDismiss

### AppTextField

Properties:
- controller
- label
- hint
- errorText
- prefixIcon
- suffixIcon
- obscureText
- keyboardType

### StatusIndicator

Properties:
- status
- label
- color
- showDot

Keep APIs small and focused. Avoid creating overly generic components with dozens of optional properties.

---

# 23. IMPLEMENTATION CONSTRAINTS

The coding agent must:

1. First inspect the existing Flutter project and understand its structure.
2. Identify existing theme definitions, fonts, navigation, and reusable components.
3. Preserve working functionality.
4. Avoid rewriting the application architecture unnecessarily.
5. Implement the design tokens first.
6. Implement reusable components next.
7. Apply the components to the relevant screens.
8. Keep the design responsive.
9. Test both small and large mobile screen sizes.
10. Ensure no visual regressions in existing functionality.

Do not replace actual avatar assets with generated placeholder graphics if real assets already exist.

Do not fabricate AI conversation states or mock backend interactions.

If an asset is unavailable, use a temporary clearly identified placeholder and document the missing asset.

---

# 24. IMPLEMENTATION PHASES

## Phase 1 — Design foundation
- Central color tokens.
- Typography.
- Spacing.
- Radius.
- Shadows.
- ThemeData.
- Light theme.

## Phase 2 — Shared components
- Buttons.
- Cards.
- Text fields.
- Avatars.
- Icons.
- Feedback cards.
- Loading and empty states.

## Phase 3 — Screen integration
- Home.
- Partner selection.
- Conversation.
- Coaching.
- Recap.
- Progress.
- Profile.

## Phase 4 — Refinement
- Responsive behavior.
- Animation.
- Accessibility.
- Dark-mode readiness.
- Visual consistency.
- Regression testing.

Implement incrementally and verify each phase before proceeding.

---

# 25. ACCEPTANCE CRITERIA

The design system is considered complete when:

[ ] All brand colors are centrally defined.

[ ] Plus Jakarta Sans is correctly integrated.

[ ] Typography styles are reusable.

[ ] Spacing and radius tokens are centralized.

[ ] Material 3 theme is configured.

[ ] All standard buttons use shared components.

[ ] All input fields use shared components.

[ ] All cards follow consistent visual rules.

[ ] Avatar components support the required states.

[ ] Conversation controls have consistent styling.

[ ] Coaching cards support all four feedback categories.

[ ] Recap cards follow the brand identity.

[ ] Dashboard charts use the brand palette.

[ ] Loading, empty, error and offline states exist.

[ ] Layouts adapt to different screen sizes.

[ ] Accessibility requirements are addressed.

[ ] Existing application functionality remains intact.

[ ] No unnecessary duplicated styling exists.

[ ] The application builds and runs successfully.

---

# 26. FINAL DESIGN DIRECTION

TalkingBud should feel like a premium, welcoming place to have meaningful conversations.

The interface should be warm without becoming childish, sophisticated without feeling corporate, and technologically advanced without constantly reminding users that they are interacting with AI.

The realistic human conversation partners are the visual heart of the application.

The brand identity supports them through:
- Forest Teal and Soft Sage.
- Warm Ivory surfaces.
- Plus Jakarta Sans typography.
- Minimal conversation-inspired graphics.
- Natural photography.
- Subtle, responsive motion.

**The final experience should communicate one thing above all else:**

"Feel comfortable. Speak naturally. Grow with every conversation."

End of specification.