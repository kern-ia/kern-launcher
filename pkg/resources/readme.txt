Kern IA — beta install

This installs the three Kern IA daemons (kern-memory, kern-orch, kern-ui) to
/usr/local/kern-ia and starts them automatically (LaunchAgents, your user account only —
nothing runs as another user or at boot for the whole machine).

This build is UNSIGNED — no Apple Developer ID certificate exists yet for Kern IA. After
installing, if macOS blocks the daemons or you see a "cannot be opened" warning, go to
System Settings -> Privacy & Security and allow it, or run:

  xattr -d com.apple.quarantine /usr/local/kern-ia/bin/*

After install, a Terminal window opens asking you to create your first account. Once
that's done, open http://127.0.0.1:7777.

Agent nodes run in Stub mode (deterministic placeholder responses) — the real multi-
provider LLM adapter (kern-agent-cli) doesn't exist yet. This is expected for this beta,
not a bug.
