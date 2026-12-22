# Upstream Skill Sources (AgentKit v2.5.0)

AgentKit uses a **fresh-first, bundled-fallback** strategy: `setup.sh` / `setup.ps1` attempts a shallow `git clone --depth 1` from the official upstream repositories below first, and falls back to the offline copy in `bundled-skills/` if offline or rate-limited. All third-party skills retain their respective upstream licenses.

| Skill | Upstream Repository | Subpath |
|---|---|---|
| `verification-before-completion` | https://github.com/obra/superpowers | `skills/verification-before-completion` |
| `planning-with-files` | https://github.com/OthmanAdi/planning-with-files | `.agents/skills/planning-with-files` |
| `tdd` | https://github.com/mattpocock/skills | `skills/engineering/tdd` |
| `grill-me` | https://github.com/mattpocock/skills | `skills/productivity/grill-me` |
| `find-skills` | https://github.com/vercel-labs/skills | `skills/find-skills` |
| `frontend-design` | https://github.com/anthropics/skills | `skills/frontend-design` |
| `web-design-guidelines` | https://github.com/vercel-labs/agent-skills | `skills/web-design-guidelines` |
| `agent-browser` | https://github.com/vercel-labs/agent-browser | `skills/agent-browser` |
| `react-best-practices` | https://github.com/vercel-labs/agent-skills | `skills/react-best-practices` |
| `antfu-skills` | https://github.com/antfu/skills | `skills/vue` |
| `expo-skills` | https://github.com/expo/skills | `plugins/expo/skills/expo-overview` |
| `react-native-skills` | https://github.com/vercel-labs/agent-skills | `skills/react-native-skills` |
| `android-skills` | https://github.com/android/skills | `jetpack-compose/jetpack-compose-performance` |
| `swiftui-agent-skill` | https://github.com/twostraws/swiftui-agent-skill | `swiftui-pro` |
| `supabase` | https://github.com/supabase/agent-skills | `skills/supabase` |
| `supabase-postgres-best-practices` | https://github.com/supabase/agent-skills | `skills/supabase-postgres-best-practices` |
| `differential-review` | https://github.com/trailofbits/skills | `plugins/differential-review/skills/differential-review` |
