# My AI Chat v3 (Flutter + Supabase + Groq/OpenRouter)

Feature: chat history (phone-e save), sidebar, rename/delete, model selector,
personality selector (+ Custom), markdown, typing effect.

## Setup
1. supabase/functions/chat/index.ts -> Supabase Edge Function "chat" e paste kore Deploy.
   Secrets: GROQ_KEY, OPENROUTER_KEY. Verify JWT OFF rakhun.
2. lib/main.dart -> shudhu anonKey bodlan.
3. GitHub repo-te (private) file gulo replace korun: lib/main.dart, pubspec.yaml,
   .github/workflows/build.yml, then Actions -> Build APK -> Artifacts.
4. Purono app uninstall kore notun APK install korun.
