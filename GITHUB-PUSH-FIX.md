# Fix: GitHub push rejected (large file)

## What’s wrong

1. **Push error:**  
   `GH001: Large files detected. File ... terraform-provider-aws_v5.100.0_x5.exe is 628.32 MB; this exceeds GitHub's file size limit of 100.00 MB`

2. **Cause:** In history, `terraform/.terraform/` (with the provider `.exe`) was committed. GitHub rejects any push that contains a file &gt; 100 MB in the whole history.

3. **Extra:** Your repo can be in **detached HEAD**. Run `git checkout main` before making new commits so you’re on the branch.

---

## Fix: Remove `terraform/.terraform` from history, then push

Run from **txodds-k8-uat01** (Git Bash or WSL is easier; PowerShell works but use the one-liner below).

### Option A — Git Filter-Branch (built-in)

```bash
cd /path/to/txodds-k8-uat01
git checkout main

# Remove terraform/.terraform from every commit on main
git filter-branch --force --index-filter "git rm -rf --cached --ignore-unmatch terraform/.terraform" --prune-empty -- main

# Push (history changed, so force push)
git push origin main --force
```

On **PowerShell** (one line):

```powershell
cd C:\Users\LukeLiwk\TXODDS\txodds-k8-uat01
git checkout main
git filter-branch --force --index-filter "git rm -rf --cached --ignore-unmatch terraform/.terraform" --prune-empty -- main
git push origin main --force
```

### Option B — If Option A fails or is too slow: reset and re-commit (lose history)

Only if you don’t care about keeping the current commit history on `main`:

```powershell
git checkout main
# Find the commit BEFORE terraform was added (e.g. 0999c97 or earlier)
git log main --oneline
git reset --soft <commit-before-terraform>
git status
# Unstage terraform/.terraform if still there
git reset HEAD terraform/.terraform 2>$null
git commit -m "Clean history: remove terraform provider binaries"
git push origin main --force
```

---

## After the fix

- **`.gitignore`** in this repo now includes `.terraform/` so the folder won’t be committed again.
- **Don’t commit** `terraform/.terraform/` or any `*.exe` under terraform; run `terraform init` locally instead.
- Stay on the branch: **`git checkout main`** before committing.

---

## Summary

| Issue | Fix |
|-------|-----|
| Push rejected (file &gt; 100 MB) | Remove `terraform/.terraform` from history (Option A or B), then `git push origin main --force` |
| Detached HEAD | `git checkout main` |
| Avoid in future | `.gitignore` already has `.terraform/`; don’t add that folder to git |
