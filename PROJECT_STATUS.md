# PixoGram (Social_Media) — Project Status & Progress Log

This file tracks the step-by-step state of the project and is updated after every milestone or code change.

---

## 1. Current Environment & Backend Status

| Component | Status | Notes |
| --- | --- | --- |
| **Flutter Project** | Active (`flutter 3.29.2`, Dart `3.7.2`) | Dependencies resolved (`flutter pub get`); builds for Web (`Chrome`) and desktop/mobile |
| **Supabase Cloud Project** | `ACTIVE_HEALTHY` | Project ID: `szvcogdwiaycvanebokd` (`Social_Media`, region `ap-southeast-1`) |
| **Database Tables (`public`)** | Created with RLS enabled | `profiles`, `posts`, `likes`, `follows`, `messages`, `comments`, `post_images` |
| **Existing Auth Accounts** | 2 users in `auth.users` | `sadat@gmail.com` (`sadat`), `kamlasabid@gmail.com` (`kamla_sabid`) |

---

## 2. Implemented Features

- **Authentication (`lib/features/auth/`):** Email/password Sign Up, Login, Forgot Password email request, Password Recovery (`AuthChangeEvent.passwordRecovery`) & new password update, Session restore on launch, Logout (`AuthController`, `LoginScreen`, `SignupScreen`, `ForgotPasswordScreen`, `ResetPasswordScreen`).
- **Feed (`lib/features/feed/`):** Post feed, compose text/photo posts, like/unlike, pull-to-refresh (`FeedController`, `FeedScreen`, `CreatePhotoPostScreen`, `PostCard`, `PostComposer`).
- **Comments (`lib/features/comments/`):** View and add comments on posts (`CommentsController`, `CommentsScreen`).
- **Profile (`lib/features/profile/`):** View profiles, edit profile/bio, follow/unfollow, scrollable photo carousel & photo post detail, plus profile customization — up to 3 unique draggable stickers (built-in badges, emoji grid, or keyboard emoji input with scale/rotation controls) and custom frosted-glass posts panel UI color via 12 curated swatches + interactive HSV 2D color plate/hex picker (`ProfileController`, `ProfileScreen`, `EditProfileScreen`, `PhotoCarouselScreen`, `PhotoPostDetailScreen`, `ProfileCustomizerDock`, `ProfileStickerView`, `profile_customization.dart`).
- **Messages (`lib/features/messages/`):** Conversation list & direct messaging with rich media support — text, large emoji rendering, image attachments (uploaded to Supabase Storage `posts` bucket under `messages/`) with optional captions and full-screen zoom viewer, and 12 built-in vector/badge stickers (`MessagesController`, `MessagesScreen`, `ChatScreen`, `RichMediaPicker`, `ChatStickers`).
- **Search (`lib/features/search/`):** User search (`SearchController`, `SearchScreen`).
- **Core (`lib/core/`, `lib/models/`):** Dark theme (`AppColors`, `AppTextStyles`), reusable widgets (`AppButton`, `AppTextField` with password visibility eye toggle, `AvatarWidget`, `LoadingWidget`), validators, time-ago helper, data models.

---

## 3. Step-by-Step Task Tracker

### Step 1 — Environment & Supabase Setup
- [x] Clone repository into `/Users/laptopparadise/Documents/Social_Media`
- [x] Install Flutter dependencies (`flutter pub get`) and verify Flutter Web serving
- [x] Connect Supabase plugin and restore paused `Social_Media` project (`szvcogdwiaycvanebokd`) to `ACTIVE_HEALTHY`
- [x] Verify database tables and existing auth accounts

### Step 2 — Forgot Password & Password Recovery Flow *(Completed)*
- [x] Create `PROJECT_STATUS.md` to track project state across updates
- [x] Add `sendPasswordResetEmail`, `updatePassword`, `cancelPasswordRecovery`, and `AuthChangeEvent.passwordRecovery` listener in `lib/features/auth/controllers/auth_controller.dart`
- [x] Create `lib/features/auth/screens/forgot_password_screen.dart`
- [x] Create `lib/features/auth/screens/reset_password_screen.dart`
- [x] Add "Forgot password?" link to `lib/features/auth/screens/login_screen.dart`
- [x] Route `AuthChangeEvent.passwordRecovery` to `ResetPasswordScreen` in `lib/app.dart`
- [x] Run `flutter analyze lib/app.dart lib/features/auth/` (0 errors, 3 pre-existing info lints) and `flutter build web --no-pub` (`✓ Built build/web`)

### Step 3 — Password Field Visibility Toggle *(Completed)*
- [x] Add an eye visibility toggle (`Icons.visibility_off` / `Icons.visibility`) inside `AppTextField` (`lib/core/widgets/app_text_field.dart`) whenever `obscureText: true`, covering Login, Sign Up, New Password, and Confirm Password fields.
- [x] Run `flutter analyze lib/core/widgets/app_text_field.dart lib/features/auth/` (0 errors, 2 pre-existing `withOpacity` info lints).

### Step 4 — Login Navigation & Input Trimming Fix *(Completed)*
- [x] Diagnosed via Supabase `auth_logs` and `edge_logs`: `POST /auth/v1/token` and `GET /rest/v1/profiles` were returning HTTP `200`, but `MaterialApp` reused the same `Navigator` after `ProfileScreen._logout()` pushed `'/login'`, keeping the UI stuck on `LoginScreen`.
- [x] Added distinct `ValueKey`s to `MaterialApp` in `lib/app.dart` (`password_recovery`, `unauthenticated`, `authenticated_<userId>`) so auth transitions reset the `Navigator` stack cleanly.
- [x] Removed redundant `Navigator.of(context).pushNamedAndRemoveUntil('/login', ...)` in `lib/features/profile/screens/profile_screen.dart` (`_logout()`).
- [x] Trimmed `email` (and `username` on signup) in `lib/features/auth/controllers/auth_controller.dart`.
- [x] Verified with `flutter analyze lib/app.dart lib/features/profile/screens/profile_screen.dart lib/features/auth/` and `flutter build web --no-pub` (`✓ Built build/web`).

### Step 5 — Known Notes / Next Planned Work
- [ ] Confirm Redirect URL in Supabase Dashboard (**Authentication → URL Configuration**) includes your running web URL (e.g., `http://localhost:56111` or deployed domain) so password reset email links redirect back to the app. Note: Supabase Auth rejected `sadat@gmail.com` on `/recover` (`Email address "sadat@gmail.com" is invalid`); use a real/valid email or custom SMTP when testing password reset emails.
- [ ] Real-time message subscriptions (`lib/features/messages/controllers/messages_controller.dart`)
- [ ] Automated widget/unit tests (`test/`)
- [x] **Messages Rich Media (`lib/features/messages/`):** Added image, emoji, and sticker sending options in direct messages (`MessageModel`, `MessagesController`, `ChatScreen`, `MessagesScreen`, `RichMediaPicker`, `ChatStickers`) backed by Supabase migration `add_messages_rich_media_columns` (`message_type`, `media_url`, `sticker_id`).
- [x] **Profile Sticker Customization & Glass Posts UI Color (`lib/features/profile/`):** Added draggable profile stickers (up to 3 unique built-in, emoji, or keyboard stickers with scale/rotation controls) and customizable frosted-glass posts panel color (12 curated swatches + interactive HSV 2D color plate, hue bar, and hex input) backed by Supabase migration `add_profile_customization_columns` (`profile_glass_color`, `profile_stickers`).

---

## 4. Update Log

- **2026-12-14 (Init):** Restored Supabase project `szvcogdwiaycvanebokd` to `ACTIVE_HEALTHY`, verified existing schema and auth accounts, and created `PROJECT_STATUS.md` before implementing the Forgot Password flow.
- **2026-12-14 (Forgot Password):** Added Forgot Password & Password Recovery flow across `AuthController`, `ForgotPasswordScreen`, `ResetPasswordScreen`, `LoginScreen`, and `App`; verified with `flutter analyze` and `flutter build web --no-pub`.
- **2026-12-14 (Password Eye Toggle):** Added password show/hide eye button to `AppTextField` in `lib/core/widgets/app_text_field.dart` and verified with `flutter analyze`.
- **2026-12-14 (Login Navigation Fix):** Fixed stuck-on-`/login` bug after logout/re-login via `ValueKey`s on `MaterialApp` in `lib/app.dart`, cleaned up `_logout()` in `lib/features/profile/screens/profile_screen.dart`, trimmed auth inputs in `AuthController`, and verified with `flutter analyze` and `flutter build web --no-pub`.
- **2026-12-17 (Messages Rich Media):** Applied Supabase migration `add_messages_rich_media_columns` (`message_type`, `media_url`, `sticker_id`), updated `MESSAGES_TABLE.sql` and `MessageModel`, added `ChatStickers` and `RichMediaPicker`, updated `MessagesController`, `ChatScreen`, and `MessagesScreen`, and verified with `flutter analyze` and `flutter build web --no-pub`.
- **2026-12-20 (Profile Sticker Customization & Glass Posts UI Color):** Applied Supabase migration `add_profile_customization_columns` (`profile_glass_color`, `profile_stickers` with hex and max-3 checks), added `profile_customization.dart`, `ProfileStickerView`, and `ProfileCustomizerDock` (curated palette + HSV 2D color plate + hue bar + hex input + built-in/emoji/keyboard sticker picker), updated `UserModel`, `ProfileController`, and `ProfileScreen` (tinting only `_ProfilePostsGlassSection`), and verified with `flutter analyze` and `flutter build web --no-pub`.
