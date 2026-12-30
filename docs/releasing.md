<!-- summary: Update the installed plugin and publish dev and main to the fork. -->
# Releasing

This checkout is a personal fork. `origin` is the fork and `upstream` is
[Yakumy/Station](https://github.com/Yakumy/Station), the original. Push only to
`origin`. Never push to `upstream`, open issues or pull requests there, or submit
Station to the Omarchy plugin marketplace. Do each step below only when the maintainer
asks for it. Local work happens on `dev`.

## Update the installed plugin

The source checkout and `~/.config/omarchy/plugins/yakumy.station` are separate Git
checkouts. The stock updater installs only committed source: it fetches the source
checkout's `HEAD` and runs `merge --ff-only`.

1. Finish and verify the source change with `python3 test/run.py all`.
2. Commit it. If the maintainer has not authorized a commit, ask. Do not copy
   uncommitted files into the installed checkout.
3. Check that the installed checkout is clean and on `main`. Its `origin` is the fork
   on GitHub:

   ```sh
   git -C ~/.config/omarchy/plugins/yakumy.station status --short --branch
   git -C ~/.config/omarchy/plugins/yakumy.station remote get-url origin
   ```

4. Fast-forward it from the source checkout, so it works before a push too, and restart
   the shell once:

   ```sh
   git -C ~/.config/omarchy/plugins/yakumy.station fetch ~/Work/Station dev
   git -C ~/.config/omarchy/plugins/yakumy.station merge --ff-only FETCH_HEAD
   omarchy restart shell
   omarchy-shell shell ping
   ```

   Once `main` is pushed, `omarchy plugin update yakumy.station --yes` does the same.

5. Compare both revisions and read `omarchy-shell yakumy.station status`.

Always restart after an update. A plugin rescan can leave an old component cached, and
`listPlugins` does not prove that the running panel uses the new code. If the panel
still shows old text, compare the installed files with the source and check the shell
process start time.

### After an amend

**Warning: never amend only to make an install convenient.** An amended commit
diverges, and the stock updater refuses it. If the maintainer requests both an amend
and an update:

1. Check that the installed checkout is clean with no unknown work, and has the
   expected origin.
2. Fetch the origin.
3. Move only the installed checkout's `main` branch to the exact fetched commit.

Never delete or reclone the checkout, and never push from it.

## Publish

1. Check the worktree, fetch `origin` and inspect divergence.
2. On the newest stable Omarchy, run `python3 test/lint/bar-upstream.py`. If it reports
   a gap, close it first ([how](omarchy-bar.md#close-a-gap)). A release never ships with one.
3. Commit the reviewed work on `dev`.
4. Fast-forward local `main` from `dev`, then return to `dev`.
5. Run `git push origin dev`, then `git push origin main`. There is no need to wait for
   CI between them. Never force push.
6. Check the remote branch commits.
