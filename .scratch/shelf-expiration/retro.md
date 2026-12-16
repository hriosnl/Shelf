# Shelf update retrospective

The update in `83b2188` and `0490f90` added shelf expiration, Launch at Login, the menu bar count and a remembered Shake to Summon preference. Review caught an incoming drag that could outlast the countdown. The regression test now covers leaving the drop area, returning and releasing elsewhere.

## Recommended improvements in priority order

1. **Protect staged items during updates.** Quitting clears the shelf and can delete the only copy of a temporary image. Add a preflight check to the update workflow. Inspect the running shelf before replacing the app. If any temporary image is present, keep the session alive until the user has saved it. For ordinary files and folders, restore the staged paths in order after restart and verify the transfer mode. Leave a restored shelf visible so Auto-Clear cannot immediately start a countdown.

2. **Run the existing suite automatically.** This checkout has no active pre-commit or pre-push hook and the repository has no CI workflow. Run `./test.sh` on Apple Silicon macOS with a GUI session for changes to the app or tests. Use the disposable host so checks leave the installed app alone. Confirm that a failing assertion fails the job.

3. **Test expiration without a wake event.** The fast tests advance time and post a wake notification together. They would still pass if ordinary timer delivery broke. Keep them and add a separate release check using the disposable host. Hide a staged file, check that it is still staged at 117 seconds and gone at 122 seconds, then verify its contents. This check passed manually during the session.

4. **Record real Mac checks separately.** Login registration used a test double and sleep was simulated. On a test account, verify a quiet login, disable the login item in System Settings and reopen the menu to check its state. Sleep past the deadline with a disposable file staged, then confirm the shelf is empty and the original survives.
